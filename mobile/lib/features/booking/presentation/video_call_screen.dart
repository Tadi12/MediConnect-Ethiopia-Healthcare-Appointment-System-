import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/error_message.dart';
import '../../../design/tokens.dart';
import '../data/booking_api_client.dart';
import '../domain/booking_models.dart';

/// In-app video consultation screen. Fetches a short-lived Agora token from
/// the backend, joins the appointment channel, and shows local and remote
/// video with mute, camera, switch-camera and end-call controls.
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({
    super.key,
    required this.accessToken,
    required this.appointmentId,
    required this.gateway,
    this.remoteLabel = 'Other participant',
  });

  final String accessToken;
  final String appointmentId;
  final VideoCallGateway gateway;
  final String remoteLabel;

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  RtcEngine? _engine;
  VideoTokenItem? _token;
  String? _error;
  bool _connecting = true;
  bool _joined = false;
  bool _muted = false;
  bool _cameraOff = false;
  int? _remoteUid;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final token = await widget.gateway.getVideoToken(
        accessToken: widget.accessToken,
        appointmentId: widget.appointmentId,
      );
      if (!mounted) return;
      _token = token;

      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(
        RtcEngineContext(
          appId: token.appId,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );
      if (!mounted) {
        await engine.release().catchError((_) {});
        return;
      }
      engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (connection, elapsed) {
            if (!mounted) return;
            setState(() {
              _joined = true;
              _connecting = false;
            });
          },
          onUserJoined: (connection, remoteUid, elapsed) {
            if (!mounted) return;
            setState(() => _remoteUid = remoteUid);
          },
          onUserOffline: (connection, remoteUid, reason) {
            if (!mounted) return;
            if (_remoteUid == remoteUid) {
              setState(() => _remoteUid = null);
            }
          },
          onError: (err, msg) {
            if (!mounted) return;
            setState(() {
              _connecting = false;
              _error = 'Video call error: $msg';
            });
          },
        ),
      );
      await engine.enableVideo();
      await engine.enableAudio();
      await engine.startPreview();
      await engine.joinChannel(
        token: token.token,
        channelId: token.channelName,
        uid: token.uid,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = errorMessageOf(e);
      });
    }
  }

  Future<void> _toggleMute() async {
    final engine = _engine;
    if (engine == null) return;
    final next = !_muted;
    await engine.muteLocalAudioStream(next);
    if (mounted) setState(() => _muted = next);
  }

  Future<void> _toggleCamera() async {
    final engine = _engine;
    if (engine == null) return;
    final next = !_cameraOff;
    await engine.muteLocalVideoStream(next);
    if (mounted) setState(() => _cameraOff = next);
  }

  Future<void> _switchCamera() async {
    await _engine?.switchCamera();
  }

  Future<void> _endCall() async {
    final engine = _engine;
    _engine = null;
    try {
      if (engine != null) {
        await engine.leaveChannel();
        await engine.release();
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      engine.leaveChannel().catchError((_) {});
      engine.release().catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine;
    final token = _token;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _error != null
                  ? _MessagePanel(
                      icon: Icons.videocam_off_outlined,
                      text: _error!,
                      onRetry: _endCall,
                    )
                  : _connecting || token == null
                  ? const _MessagePanel(
                      icon: Icons.videocam_outlined,
                      text: 'Connecting to video call...',
                    )
                  : _remoteUid != null && engine != null
                  ? AgoraVideoView(
                      controller: VideoViewController.remote(
                        rtcEngine: engine,
                        canvas: VideoCanvas(uid: _remoteUid),
                        connection: RtcConnection(channelId: token.channelName),
                      ),
                    )
                  : _MessagePanel(
                      icon: Icons.person_outline_rounded,
                      text: _joined
                          ? 'Waiting for ${widget.remoteLabel} to join...'
                          : 'Connecting to video call...',
                    ),
            ),
            if (engine != null && token != null && _remoteUid != null)
              Positioned(
                top: Space.s12,
                right: Space.s12,
                child: Container(
                  width: 108,
                  height: 152,
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _cameraOff
                      ? const Center(
                          child: Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white70,
                          ),
                        )
                      : AgoraVideoView(
                          controller: VideoViewController(
                            rtcEngine: engine,
                            canvas: const VideoCanvas(uid: 0),
                          ),
                        ),
                ),
              ),
            Positioned(
              top: Space.s12,
              left: Space.s12,
              right: 132,
              child: Text(
                widget.remoteLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: Space.s24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CallButton(
                    icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    label: _muted ? 'Unmute' : 'Mute',
                    onPressed: _toggleMute,
                  ),
                  const SizedBox(width: Space.s16),
                  _CallButton(
                    icon: _cameraOff
                        ? Icons.videocam_off_rounded
                        : Icons.videocam_rounded,
                    label: _cameraOff ? 'Camera on' : 'Camera off',
                    onPressed: _toggleCamera,
                  ),
                  const SizedBox(width: Space.s16),
                  _CallButton(
                    icon: Icons.cameraswitch_rounded,
                    label: 'Flip',
                    onPressed: _switchCamera,
                  ),
                  const SizedBox(width: Space.s16),
                  _CallButton(
                    icon: Icons.call_end_rounded,
                    label: 'End',
                    background: Colors.redAccent,
                    onPressed: _endCall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 64),
            const SizedBox(height: Space.s16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: Space.s16),
              FilledButton(onPressed: onRetry, child: const Text('Close')),
            ],
          ],
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.background = Colors.white24,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: background,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Icon(icon, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: Space.s4),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ],
    );
  }
}
