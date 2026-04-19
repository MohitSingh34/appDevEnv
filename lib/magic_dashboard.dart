import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:xterm/xterm.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:file_picker/file_picker.dart';
import 'package:gal/gal.dart';
import 'package:flutter/services.dart';

class MagicDashboard extends StatefulWidget {
  final String secretPassword;
  final String baseUrl;

  const MagicDashboard({
    super.key,
    required this.secretPassword,
    required this.baseUrl,
  });

  @override
  State<MagicDashboard> createState() => _MagicDashboardState();
}

class _MagicDashboardState extends State<MagicDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late io.Socket _socket;
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 90), // Longer for recording/screenshot
    validateStatus: (status) => true, // Handle all statuses manually
  ));
  final TextEditingController _magicController = TextEditingController();
  final TextEditingController _screenTimeController = TextEditingController(text: '10');
  final TextEditingController _camTimeController = TextEditingController(text: '5');
  
  // Terminal Session Management
  final Map<String, Terminal> _terminals = {};
  String? _activeTerminalId;
  int _sessionCount = 0;

  bool _isConnected = false;
  String? _mediaUrl;
  bool _isImage = true;
  VideoPlayerController? _videoController;
  final TransformationController _transformationController = TransformationController();
  bool _isCtrl = false;
  bool _isRecording = false;
  String _recordingTime = "00:00";
  Timer? _recordingTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    
    // 🛡️ Stop video playback when switching tabs to reduce log flooding
    _tabController.addListener(() {
      if (_tabController.index != 0 || _tabController.indexIsChanging) {
        _videoController?.pause();
      }
    });

    _initSocket();
  }

  void _initSocket() {
    _socket = io.io(widget.baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'auth': {'token': widget.secretPassword},
      'extraHeaders': {'ngrok-skip-browser-warning': 'true'},
    });

    _socket.onConnect((_) {
      print("Connected to Socket at ${widget.baseUrl}");
      setState(() => _isConnected = true);
      if (_terminals.isEmpty) {
        _createNewTerminalSession();
      }
    });

    _socket.on('terminal-data', (data) {
      if (data is Map && data['tabId'] != null && data['data'] != null) {
        _terminals[data['tabId']]?.write(data['data']);
      }
    });

    _socket.onDisconnect((_) => setState(() => _isConnected = false));
  }

  void _createNewTerminalSession() {
    _sessionCount++;
    final sessionId = 's_$_sessionCount';
    final terminal = Terminal();
    
    terminal.onOutput = (data) {
      String payload = data;
      if (_isCtrl && data.length == 1) {
        int charCode = data.codeUnitAt(0);
        if (charCode >= 97 && charCode <= 122) {
          payload = String.fromCharCode(charCode - 96);
        }
        setState(() => _isCtrl = false);
      }
      _socket.emit('terminal-input', {'tabId': sessionId, 'data': payload});
    };

    setState(() {
      _terminals[sessionId] = terminal;
      _activeTerminalId = sessionId;
    });

    _socket.emit('start-session', sessionId);
    terminal.write('\r\n\x1b[33mEstablishing secure link (Tab $_sessionCount)...\x1b[0m\r\n');
  }

  Future<void> _fetchMedia(String endpoint, bool isImage, {String method = 'GET', Map<String, dynamic>? data}) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Requesting media... ⏳')));
      
      if (data != null && data.containsKey('duration')) {
        int duration = data['duration'];
        setState(() {
          _isRecording = true;
          _recordingTime = "00:${duration.toString().padLeft(2, '0')}";
        });
        
        int remaining = duration;
        _recordingTimer?.cancel();
        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          remaining--;
          if (remaining <= 0) {
            timer.cancel();
          }
          if (mounted) {
             setState(() => _recordingTime = "00:${remaining.toString().padLeft(2, '0')}");
          }
        });
      }

      final response = await _dio.request(
        '${widget.baseUrl}$endpoint',
        data: data,
        options: Options(
          method: method,
          headers: {
            'Authorization': widget.secretPassword,
            'ngrok-skip-browser-warning': 'true',
            'Accept': isImage ? 'image/png, image/jpeg, */*' : 'video/mp4, */*',
          },
          responseType: ResponseType.bytes,
          contentType: data != null ? 'application/json' : null,
        ),
      );

      if (response.statusCode != 200) {
        throw "Server error: ${response.statusCode}";
      }

      final tempDir = await getTemporaryDirectory();
      final extension = isImage ? 'png' : 'mp4';
      final file = File('${tempDir.path}/media_${DateTime.now().millisecondsSinceEpoch}.$extension');
      await file.writeAsBytes(response.data);

      setState(() {
        _mediaUrl = file.path;
        _isImage = isImage;
        _isRecording = false;
      });
      _recordingTimer?.cancel();

      if (!isImage) {
        _videoController?.dispose();
        _videoController = VideoPlayerController.file(file);
        
        await _videoController!.initialize();
        setState(() {});
        await _videoController!.play();
        await _videoController!.setLooping(true);
      }
    } catch (e) {
      if (!mounted) return;
      print("MEDIA_FETCH_ERROR: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _zoom(double factor) {
    final Matrix4 current = _transformationController.value;
    final double currentScale = current.getMaxScaleOnAxis();
    final double newScale = (currentScale * factor).clamp(0.5, 5.0);
    
    _transformationController.value = Matrix4.diagonal3Values(newScale, newScale, 1.0);
  }

  void _togglePlayPause() {
    if (_videoController != null) {
      setState(() {
        _videoController!.value.isPlaying ? _videoController!.pause() : _videoController!.play();
      });
    }
  }

  void _openFullscreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMediaPage(
          mediaUrl: _mediaUrl!,
          isImage: _isImage,
          videoController: _videoController,
        ),
      ),
    );
  }

  Future<void> _saveMedia() async {
    if (_mediaUrl == null) return;
    try {
      bool hasAccess = await Gal.hasAccess();
      if (!hasAccess) await Gal.requestAccess();
      
      if (_isImage) {
        await Gal.putImage(_mediaUrl!);
      } else {
        await Gal.putVideo(_mediaUrl!);
      }
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to Gallery! 💾✨')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
  }

  Future<void> _uploadMusic() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
      if (result != null) {
        File file = File(result.files.single.path!);
        FormData formData = FormData.fromMap({
          "audioFile": await MultipartFile.fromFile(file.path, filename: result.files.single.name),
        });

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uploading music... 📤')));
        
        await _dio.post(
          '${widget.baseUrl}/api/playaudio',
          data: formData,
          options: Options(
            headers: {
              'Authorization': widget.secretPassword,
              'ngrok-skip-browser-warning': 'true',
            },
          ),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Music sent to Xubuntu! 🎵')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _socket.dispose();
    _videoController?.dispose();
    _magicController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _videoController?.pause();
          _videoController?.dispose();
          _videoController = null;
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF030312),
        appBar: AppBar(
          title: Text('Magic Dashboard', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _videoController?.pause();
              Navigator.pop(context);
            },
          ),
          actions: [
            IconButton(onPressed: () => setState(() => _mediaUrl = null), icon: const Icon(Icons.refresh))
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: Colors.deepPurpleAccent,
            tabs: const [
              Tab(icon: Icon(Icons.dashboard), text: 'Control'),
              Tab(icon: Icon(Icons.terminal), text: 'Terminal'),
              Tab(icon: Icon(Icons.music_note), text: 'Audio'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildControlTab(),
            _buildTerminalTab(),
            _buildAudioTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildControlTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildHeader('Vision & Recording'),
          Row(
            children: [
              _buildActionButton('Screenshot', Icons.camera, () => _fetchMedia('/api/screenshot', true)),
              const SizedBox(width: 8),
              _buildActionButton('Camera Photo', Icons.visibility, () => _fetchMedia('/api/spyphoto', true)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Screen (sec)', style: TextStyle(fontSize: 12, color: Colors.white70)),
                      TextField(
                        controller: _screenTimeController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          fillColor: Colors.white10,
                          filled: true,
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Cam (sec)', style: TextStyle(fontSize: 12, color: Colors.white70)),
                      TextField(
                        controller: _camTimeController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          fillColor: Colors.white10,
                          filled: true,
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildActionButton('Record Screen', Icons.screen_share, () => _fetchMedia('/api/screenrecord', false, method: 'POST', data: {'duration': int.tryParse(_screenTimeController.text) ?? 10})),
              const SizedBox(width: 8),
              _buildActionButton('Recording Camera', Icons.videocam, () => _fetchMedia('/api/spycam', false, method: 'POST', data: {'duration': int.tryParse(_camTimeController.text) ?? 5})),
            ],
          ),
          if (_isRecording)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12.0),
              child: Center(
                child: Text('🔴 Recording Finish in: $_recordingTime', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              ),
            ),
          const SizedBox(height: 16),
          _buildHeader('Magic Message'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _magicController,
                  decoration: InputDecoration(
                    hintText: 'Type magic message...',
                    fillColor: Colors.white10,
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () {
                  _dio.post('${widget.baseUrl}/api/message', 
                    data: {'text': _magicController.text},
                    options: Options(headers: {'Authorization': widget.secretPassword, 'ngrok-skip-browser-warning': 'true'})
                  );
                  _magicController.clear();
                },
                icon: const Icon(Icons.auto_awesome),
                style: IconButton.styleFrom(backgroundColor: Colors.deepPurpleAccent),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_mediaUrl != null) 
            Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 400,
                        width: double.infinity,
                        color: Colors.black,
                        child: InteractiveViewer(
                          transformationController: _transformationController,
                          panEnabled: true,
                          scaleEnabled: true,
                          minScale: 0.5,
                          maxScale: 5.0,
                          boundaryMargin: const EdgeInsets.all(20),
                          child: Center(
                            child: _isImage
                              ? Image.file(File(_mediaUrl!), fit: BoxFit.contain)
                              : (_videoController?.value.isInitialized ?? false
                                  ? AspectRatio(
                                      aspectRatio: _videoController!.value.aspectRatio,
                                      child: VideoPlayer(_videoController!),
                                    )
                                  : const CircularProgressIndicator()),
                          ),
                        ),
                      ),
                      // Overlay Controls
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Column(
                          children: [
                            _buildCircleButton(Icons.add, () => _zoom(1.2)),
                            const SizedBox(height: 8),
                            _buildCircleButton(Icons.remove, () => _zoom(0.8)),
                            const SizedBox(height: 8),
                            _buildCircleButton(Icons.fullscreen, _openFullscreen, color: Colors.blueAccent),
                          ],
                        ),
                      ),
                      if (!_isImage && _videoController != null)
                        Positioned(
                          bottom: 20,
                          child: _buildCircleButton(
                            _videoController!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                            _togglePlayPause,
                            size: 50,
                            color: Colors.blueAccent.withValues(alpha: 0.7),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _saveMedia,
                  icon: const Icon(Icons.save_alt),
                  label: const Text('SAVE TO GALLERY 💾'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade700,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ).animate().fadeIn(),
        ],
      ),
    );
  }

  Widget _buildTerminalTab() {
    return Column(
      children: [
        Container(
          height: 48,
          color: Colors.white10,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _terminals.keys.map((id) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: ChoiceChip(
                      label: Text(id.replaceAll('s_', 'Session ')),
                      selected: _activeTerminalId == id,
                      onSelected: (val) => setState(() => _activeTerminalId = id),
                    ),
                  )).toList(),
                ),
              ),
              IconButton(onPressed: _createNewTerminalSession, icon: const Icon(Icons.add, color: Colors.blueAccent)),
            ],
          ),
        ),
        Expanded(
          child: _activeTerminalId != null
              ? TerminalView(_terminals[_activeTerminalId!]!)
              : const Center(child: Text('No active session')),
        ),
        _buildVirtualKeyboard(),
      ],
    );
  }

  Widget _buildVirtualKeyboard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      color: Colors.white10,
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildKeyButton('TAB', '\t'),
                _buildKeyButton('ESC', '\x1b'),
                _buildKeyButton('CTRL', '', color: _isCtrl ? Colors.red : null, onTap: () => setState(() => _isCtrl = !_isCtrl)),
                _buildKeyButton('CTRL+C', '\x03'),
                _buildKeyButton('CTRL+Z', '\x1a'),
                _buildKeyButton('ENTER', '\r'),
                if (_activeTerminalId != null)
                  _buildKeyButton('KILL 🔪', '', color: Colors.redAccent, onTap: () => _socket.emit('force-kill', _activeTerminalId)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildKeyButton('←', '\x1b[D'),
              const SizedBox(width: 8),
              _buildKeyButton('↓', '\x1b[B'),
              const SizedBox(width: 8),
              _buildKeyButton('↑', '\x1b[A'),
              const SizedBox(width: 8),
              _buildKeyButton('→', '\x1b[C'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAudioTab() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildHeader('Remote Audio Control'),
          const Icon(Icons.music_note, size: 100, color: Colors.deepPurpleAccent).animate().shake(hz: 2, duration: 1.seconds),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _uploadMusic,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Upload & Play'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurpleAccent, padding: const EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        await _dio.post('/api/musicroko');
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Music Stopped! 🛑')));
                      } catch (e) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to stop: $e')));
                      }
                    },
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop Music'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, padding: const EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title) {
    return Text(title, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white70));
  }

  Widget _buildActionButton(String label, IconData icon, VoidCallback onPressed) {
    return Expanded(
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.indigo.shade800,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildKeyButton(String label, String data, {Color? color, VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: Material(
        color: color ?? Colors.white24,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap ?? () {
            if (_activeTerminalId != null) {
               _terminals[_activeTerminalId!]!.onOutput!(data);
            }
          },
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
        ),
      ),
    );
  }

  Widget _buildCircleButton(IconData icon, VoidCallback onTap, {double size = 40, Color? color}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color ?? Colors.black54,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.6),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Fullscreen Media Page (Handles Landscape Rotation)
// -----------------------------------------------------------------------------
class FullscreenMediaPage extends StatefulWidget {
  final String mediaUrl;
  final bool isImage;
  final VideoPlayerController? videoController;

  const FullscreenMediaPage({
    super.key,
    required this.mediaUrl,
    required this.isImage,
    this.videoController,
  });

  @override
  State<FullscreenMediaPage> createState() => _FullscreenMediaPageState();
}

class _FullscreenMediaPageState extends State<FullscreenMediaPage> {
  final TransformationController _transformationController = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // 🕒 Real-time Seeker Updates
    widget.videoController?.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _transformationController.dispose();
    super.dispose();
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  void _handleDoubleTap() {
    if (_transformationController.value != Matrix4.identity()) {
      _transformationController.value = Matrix4.identity();
    } else {
      final position = _doubleTapDetails!.localPosition;
      _transformationController.value = Matrix4.identity()
        ..translate(-position.dx * 2, -position.dy * 2)
        ..scale(3.0);
    }
  }

  void _zoom(double factor) {
    final Matrix4 current = _transformationController.value;
    final double currentScale = current.getMaxScaleOnAxis();
    final double newScale = (currentScale * factor).clamp(0.5, 5.0);
    _transformationController.value = Matrix4.diagonal3Values(newScale, newScale, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final videoPos = widget.videoController?.value.position.inMilliseconds.toDouble() ?? 0.0;
    final videoDur = widget.videoController?.value.duration.inMilliseconds.toDouble() ?? 1.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onDoubleTapDown: _handleDoubleTapDown,
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.5,
              maxScale: 5.0,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              child: Center(
                child: Container(
                  // ✨ Professional Media Frame
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24, width: 2),
                    boxShadow: [BoxShadow(color: Colors.blueAccent.withValues(alpha: 0.1), blurRadius: 20, spreadRadius: 5)],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: widget.isImage
                        ? Image.file(File(widget.mediaUrl), fit: BoxFit.contain)
                        : (widget.videoController != null && widget.videoController!.value.isInitialized
                            ? AspectRatio(
                                aspectRatio: widget.videoController!.value.aspectRatio,
                                child: VideoPlayer(widget.videoController!),
                              )
                            : const CircularProgressIndicator()),
                  ),
                ),
              ),
            ),
          ),
          
          // Professional Control Overlay
          Positioned(
            top: 30,
            left: 20,
            child: _btn(Icons.close, () => Navigator.pop(context), color: Colors.black45),
          ),

          Positioned(
            top: 30,
            right: 20,
            child: Column(
              children: [
                _btn(Icons.add, () => _zoom(1.4)),
                const SizedBox(height: 12),
                _btn(Icons.remove, () => _zoom(0.7)),
                const SizedBox(height: 12),
                _btn(Icons.restart_alt, () => _transformationController.value = Matrix4.identity(), color: Colors.orangeAccent.withValues(alpha: 0.6)),
              ],
            ),
          ),

          if (!widget.isImage && widget.videoController != null)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 🎞️ Video Seeker
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                      activeTrackColor: Colors.blueAccent,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.blueAccent,
                    ),
                    child: Slider(
                      value: videoPos.clamp(0, videoDur),
                      max: videoDur,
                      onChanged: (val) {
                        setState(() {
                          widget.videoController!.seekTo(Duration(milliseconds: val.toInt()));
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  _btn(
                    widget.videoController!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                    () => setState(() {
                      widget.videoController!.value.isPlaying ? widget.videoController!.pause() : widget.videoController!.play();
                    }),
                    size: 55,
                    color: Colors.blueAccent.withValues(alpha: 0.6),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap, {double size = 45, Color? color}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color ?? Colors.white10,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, spreadRadius: 1)],
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.55),
      ),
    );
  }
}
