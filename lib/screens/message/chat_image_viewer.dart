import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ChatImagePreview extends StatelessWidget {
  final Uint8List imageBytes;

  const ChatImagePreview({super.key, required this.imageBytes});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'View chat image',
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => ChatImageViewer(imageBytes: imageBytes),
            ),
          );
        },
        child: Image.memory(
          imageBytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const ColoredBox(
            color: Color(0xFFE5E7EB),
            child: Center(child: Icon(Icons.broken_image_outlined, size: 40)),
          ),
        ),
      ),
    );
  }
}

class ChatImageViewer extends StatefulWidget {
  final Uint8List imageBytes;

  const ChatImageViewer({super.key, required this.imageBytes});

  @override
  State<ChatImageViewer> createState() => _ChatImageViewerState();
}

class _ChatImageViewerState extends State<ChatImageViewer> {
  static const _galleryChannel = MethodChannel('com.gosika.app/chat_gallery');

  bool _isSaving = false;

  Future<void> _saveToGallery() async {
    setState(() => _isSaving = true);
    try {
      final savedUri = await _galleryChannel.invokeMethod<String>(
        'saveChatImage',
        {'imageBytes': widget.imageBytes},
      );
      if (savedUri == null || savedUri.isEmpty) {
        throw PlatformException(
          code: 'save_failed',
          message: 'The image was not saved to Gallery.',
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Image saved to Gallery')));
      }
    } on PlatformException catch (error) {
      if (mounted) {
        final message = error.code == 'permission_denied'
            ? 'Storage permission is required to save this image.'
            : 'Could not save image: ${error.message ?? error.code}';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gallery saving is unavailable.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final supportsGallerySave =
        Theme.of(context).platform == TargetPlatform.android;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Image'),
        actions: [
          if (supportsGallerySave)
            IconButton(
              tooltip: 'Save to Gallery',
              onPressed: _isSaving ? null : _saveToGallery,
              icon: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_outlined),
            ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Image.memory(
            widget.imageBytes,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white,
              size: 56,
            ),
          ),
        ),
      ),
    );
  }
}
