import 'package:flutter/material.dart';

import '../../../../shared/services/api_service.dart';
import '../../../../shared/theme/colors.dart';

/// Satisfaction review shown on a closed support ticket. Submitting feeds the
/// Home screen "Why customers love Glaya" testimonial carousel.
class SupportReviewForm extends StatefulWidget {
  final String ticketId;
  final VoidCallback? onSubmitted;

  const SupportReviewForm({super.key, required this.ticketId, this.onSubmitted});

  @override
  State<SupportReviewForm> createState() => _SupportReviewFormState();
}

class _SupportReviewFormState extends State<SupportReviewForm> {
  final _commentController = TextEditingController();
  int _rating = 0;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0 || _submitting) return;
    setState(() => _submitting = true);
    try {
      await ApiService.dio.post(
        '/support/tickets/${widget.ticketId}/review',
        data: {
          'rating': _rating,
          'comment': _commentController.text.trim(),
        },
      );
      setState(() => _submitted = true);
      widget.onSubmitted?.call();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to submit review')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Thanks for your feedback!',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What was your issue and did you get it resolved?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(5, (i) {
              final selected = i < _rating;
              return GestureDetector(
                onTap: () => setState(() => _rating = i + 1),
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    selected ? Icons.star : Icons.star_border,
                    size: 30,
                    color: selected ? Colors.amber : const Color(0xFFCCCCCC),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _commentController,
            maxLines: 3,
            maxLength: 2000,
            decoration: InputDecoration(
              hintText: 'Tell us about your experience...',
              filled: true,
              fillColor: const Color(0xFFF7F7F7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _rating > 0 && !_submitting ? _submit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: GlayaColors.berry,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit review',
                      style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
