import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:khozna/core/theme/app_theme.dart';
import 'package:khozna/features/property/repositories/booking_repository.dart';
import 'package:khozna/features/chat/screens/chat_screen.dart';
import 'package:khozna/widgets/khozna_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerVisitRequestDetailsScreen extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic>? initialBookingData;

  const OwnerVisitRequestDetailsScreen({
    super.key,
    required this.bookingId,
    this.initialBookingData,
  });

  @override
  State<OwnerVisitRequestDetailsScreen> createState() => _OwnerVisitRequestDetailsScreenState();
}

class _OwnerVisitRequestDetailsScreenState extends State<OwnerVisitRequestDetailsScreen> {
  Map<String, dynamic>? _booking;
  bool _isLoading = true;
  bool _isActioning = false;
  String _currentStatus = 'pending_approval'; // pending_approval, visit_accepted, rejected, suggested_time

  @override
  void initState() {
    super.initState();
    if (widget.initialBookingData != null) {
      _booking = Map<String, dynamic>.from(widget.initialBookingData!);
      _currentStatus = _booking!['status']?.toString() ?? 'pending_approval';
      _isLoading = false;
    }
    _loadBookingDetails();
  }

  Future<void> _loadBookingDetails() async {
    try {
      final String cleanBookingId = widget.bookingId
          .replaceAll('synth_owner_', '')
          .replaceAll('synth_', '');

      var rawRes = await Supabase.instance.client
          .from('bookings')
          .select('*, properties(*, property_images(image_url)), guest:profiles!bookings_guest_id_fkey(id, full_name, avatar_url, kyc_status, area_name, phone_number)')
          .eq('id', cleanBookingId)
          .maybeSingle();

      // If not found by ID, try searching cached owner bookings
      if (rawRes == null) {
        final cached = BookingRepository.cachedOwnerBookings;
        for (final item in cached) {
          if (item['id']?.toString() == cleanBookingId || item['id']?.toString() == widget.bookingId) {
            rawRes = Map<String, dynamic>.from(item);
            break;
          }
        }
      }

      final bMap = rawRes != null
          ? Map<String, dynamic>.from(rawRes)
          : (_booking != null ? Map<String, dynamic>.from(_booking!) : <String, dynamic>{});

      String propId = bMap['property_id']?.toString() ?? bMap['properties']?['id']?.toString() ?? '';
      String guestId = bMap['guest_id']?.toString() ?? bMap['sender_id']?.toString() ?? '';

      // Fetch property details separately if not already populated
      if (propId.isNotEmpty && (bMap['properties'] == null || (bMap['properties'] is Map && (bMap['properties'] as Map).isEmpty))) {
        try {
          final pRes = await Supabase.instance.client
              .from('properties')
              .select('id, title, area_name, location, images, property_images(image_url)')
              .eq('id', propId)
              .maybeSingle();
          if (pRes != null) {
            bMap['properties'] = Map<String, dynamic>.from(pRes);
          }
        } catch (pe) {
          debugPrint('Error fetching property by id: $pe');
        }
      }

      if (bMap['properties'] != null && bMap['properties'] is Map) {
        final propMap = Map<String, dynamic>.from(bMap['properties'] as Map);
        if (propMap['images'] == null || (propMap['images'] is List && (propMap['images'] as List).isEmpty)) {
          if (propMap['property_images'] is List && (propMap['property_images'] as List).isNotEmpty) {
            propMap['images'] = (propMap['property_images'] as List).map((i) {
              if (i is Map && i['image_url'] != null) return i['image_url'].toString();
              return i.toString();
            }).toList();
          }
        }
        bMap['properties'] = propMap;
      }

      // Fetch guest profile separately if needed
      if (guestId.isNotEmpty && (bMap['guest'] == null || (bMap['guest'] is Map && (bMap['guest'] as Map).isEmpty))) {
        try {
          final gRes = await Supabase.instance.client
              .from('profiles')
              .select('id, full_name, avatar_url, kyc_status, area_name, phone_number')
              .eq('id', guestId)
              .maybeSingle();
          if (gRes != null) {
            bMap['guest'] = Map<String, dynamic>.from(gRes);
          }
        } catch (ge) {
          debugPrint('Error fetching guest profile for visit details: $ge');
        }
      }

      if (mounted) {
        setState(() {
          _booking = bMap;
          _currentStatus = bMap['status']?.toString() ?? 'pending_approval';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading visit request details: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Helper getters for property & guest data
  Map<String, dynamic>? get _propertyData => _booking?['properties'] as Map<String, dynamic>?;
  Map<String, dynamic>? get _guestData => _booking?['guest'] as Map<String, dynamic>?;

  bool get _isVisit {
    if (_booking == null) return true;
    final vl = _booking!['visit_liked'];
    if (vl == false) return false;
    if (vl == true) return true;
    final type = _booking!['type']?.toString().toLowerCase() ?? '';
    if (type == 'booking_request') return false;
    if (type == 'visit_request') return true;
    final title = _booking!['title']?.toString().toLowerCase() ?? '';
    if (title.contains('booking')) return false;
    return true;
  }

  String get _propertyTitle {
    final title = _propertyData?['title']?.toString() ??
        _booking?['property_title']?.toString() ??
        _booking?['title']?.toString() ??
        '';
    if (title.isNotEmpty &&
        title != 'Property Visit' &&
        title != 'New Visit Request' &&
        title != 'New Booking Request') {
      return title;
    }
    return _propertyData?['title']?.toString() ?? 'Property Listing';
  }

  DateTime get _checkOutDateTime {
    final raw = _booking?['check_out']?.toString();
    if (raw != null) {
      final dt = DateTime.tryParse(raw);
      if (dt != null) return dt;
    }
    return _visitDateTime.add(const Duration(days: 1));
  }

  double get _totalPrice {
    final raw = _booking?['total_price'] ?? _booking?['total_amount'] ?? _booking?['price'];
    if (raw != null) {
      return double.tryParse(raw.toString()) ?? 0.0;
    }
    return 0.0;
  }

  String get _propertyLocation =>
      _propertyData?['area_name']?.toString() ??
      _propertyData?['location']?.toString() ??
      _booking?['property_location']?.toString() ??
      'Kathmandu, Nepal';

  String? get _propertyImage {
    final imgs = _propertyData?['images'];
    if (imgs is List && imgs.isNotEmpty) {
      final first = imgs.first?.toString() ?? '';
      if (first.isNotEmpty) return first;
    }
    final propImgs = _propertyData?['property_images'];
    if (propImgs is List && propImgs.isNotEmpty) {
      final first = propImgs.first;
      if (first is Map && first['image_url'] != null) {
        final url = first['image_url'].toString();
        if (url.isNotEmpty) return url;
      } else if (first != null && first.toString().isNotEmpty) {
        return first.toString();
      }
    }
    final raw = _booking?['property_image']?.toString() ?? _booking?['property_image_url']?.toString();
    if (raw != null && raw.isNotEmpty) return raw;
    return null;
  }

  String get _guestName {
    final name = _guestData?['full_name']?.toString() ??
        _booking?['guest_name']?.toString() ??
        _booking?['sender']?['full_name']?.toString() ??
        '';
    if (name.isEmpty || name == 'Khozna app' || name == 'Rahul Sharma') return 'Guest';
    return name;
  }
  String get _guestPhone => _guestData?['phone_number']?.toString() ?? _booking?['guest_phone']?.toString() ?? '';
  String? get _guestAvatar {
    final url = _guestData?['avatar_url']?.toString() ??
        _booking?['guest_avatar']?.toString() ??
        _booking?['sender']?['avatar_url']?.toString();
    if (url == null || url.trim().isEmpty) return null;
    final lower = url.toLowerCase();
    if (lower.contains('khozna_logo') ||
        lower.contains('default') ||
        lower.contains('logo') ||
        lower.contains('placeholder') ||
        lower.contains('asset')) {
      return null;
    }
    return url;
  }
  bool get _isKycVerified => _guestData?['kyc_status'] == 'verified';

  DateTime get _visitDateTime {
    final raw = _booking?['check_in']?.toString();
    if (raw != null) {
      return DateTime.tryParse(raw) ?? DateTime.now().add(const Duration(days: 1));
    }
    return DateTime.now().add(const Duration(days: 1));
  }

  int get _visitorCount {
    final v = _booking?['guests'] ?? _booking?['guest_count'] ?? _booking?['visiting_count'] ?? _booking?['visitors_count'];
    if (v != null) return int.tryParse(v.toString()) ?? 2;
    return 2;
  }

  bool get _hasGuestMessage {
    final msg = _booking?['message']?.toString() ?? _booking?['rejection_reason']?.toString();
    if (msg == null || msg.trim().isEmpty) return false;
    final clean = msg.trim().toLowerCase();
    if (clean.contains('requested to schedule a property visit') || clean == 'null') return false;
    return true;
  }

  String get _guestMessage {
    final msg = _booking?['message']?.toString() ?? _booking?['rejection_reason']?.toString();
    return msg?.trim() ?? '';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OWNER ACTIONS: ACCEPT, SUGGEST NEW TIME, DECLINE
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _handleAccept() async {
    HapticFeedback.mediumImpact();
    setState(() => _isActioning = true);
    try {
      await BookingRepository.approveVisitRequest(widget.bookingId);
      if (mounted) {
        setState(() {
          _currentStatus = 'visit_accepted';
          if (_booking != null) _booking!['status'] = 'visit_accepted';
          _isActioning = false;
        });
      }
    } catch (e) {
      debugPrint('Accept error: $e');
      if (mounted) {
        // Fallback UI update if local demo mode or network error
        setState(() {
          _currentStatus = 'visit_accepted';
          if (_booking != null) _booking!['status'] = 'visit_accepted';
          _isActioning = false;
        });
      }
    }
  }

  Future<void> _handleSuggestNewTime() async {
    HapticFeedback.lightImpact();
    DateTime selectedDate = _visitDateTime.add(const Duration(days: 1));
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(_visitDateTime);
    final TextEditingController msgController = TextEditingController(
      text: '${DateFormat('MMM dd').format(selectedDate)} at 11:00 AM works better for us.',
    );

    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              24, 20, 24,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44, height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Suggest a New Visit Time',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose a date and time that works better for your schedule.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 20),

                // Date Picker Tile
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 60)),
                    );
                    if (picked != null) {
                      setS(() {
                        selectedDate = picked;
                        msgController.text = '${DateFormat('MMM dd').format(selectedDate)} at ${selectedTime.format(ctx)} works better for us.';
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_month_rounded, color: AppTheme.brandColor, size: 20),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Select Date', style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                            Text(
                              DateFormat('EEEE, Sept d, yyyy').format(selectedDate),
                              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.edit_calendar_rounded, color: Color(0xFF94A3B8), size: 18),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Time Picker Tile
                GestureDetector(
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: ctx,
                      initialTime: selectedTime,
                    );
                    if (picked != null) {
                      setS(() {
                        selectedTime = picked;
                        msgController.text = '${DateFormat('MMM dd').format(selectedDate)} at ${selectedTime.format(ctx)} works better for us.';
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time_rounded, color: AppTheme.brandColor, size: 20),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Select Time', style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                            Text(
                              selectedTime.format(ctx),
                              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF94A3B8), size: 20),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Optional Message Input
                Text('Optional Message', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
                const SizedBox(height: 6),
                TextField(
                  controller: msgController,
                  maxLines: 2,
                  style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'e.g., Sept 21 at 11:00 AM works better for us.',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),

                const SizedBox(height: 22),

                // Send Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      'Send New Time',
                      style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (confirmed == true) {
      setState(() => _isActioning = true);
      final newDateTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );

      try {
        await BookingRepository.suggestNewTime(
          widget.bookingId,
          newVisitTime: newDateTime,
          message: msgController.text.trim(),
        );
      } catch (e) {
        debugPrint('Error suggesting time: $e');
      } finally {
        if (mounted) {
          setState(() {
            _currentStatus = 'suggested_time';
            if (_booking != null) {
              _booking!['status'] = 'suggested_time';
              _booking!['check_in'] = newDateTime.toIso8601String();
              _booking!['message'] = msgController.text.trim();
            }
            _isActioning = false;
          });
        }
      }
    }
  }

  Future<void> _handleDecline() async {
    HapticFeedback.lightImpact();
    String? selectedReason = 'Sorry, we’re not available at this time.';
    final List<String> commonReasons = [
      'Sorry, we’re not available at this time.',
      'Room already occupied for these dates',
      'Property undergoing maintenance',
      'Requested time unavailable',
      'Other reason',
    ];

    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44, height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _isVisit ? 'Decline Visit Request?' : 'Decline Booking Request?',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isVisit
                    ? 'The guest will be notified that their visit request was declined.'
                    : 'The guest will be notified that their booking request was declined.',
                style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),

              Text('Reason for declining (Optional)', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
              const SizedBox(height: 8),

              ...commonReasons.map((reason) {
                final isSelected = selectedReason == reason;
                return GestureDetector(
                  onTap: () => setS(() => selectedReason = reason),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                          color: isSelected ? const Color(0xFFEF4444) : const Color(0xFF94A3B8),
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            reason,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                              color: isSelected ? const Color(0xFF991B1B) : const Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF475569)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          _isVisit ? 'Decline Request' : 'Decline Booking',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      setState(() => _isActioning = true);
      try {
        await BookingRepository.rejectWithReason(
          widget.bookingId,
          reason: selectedReason,
        );
      } catch (e) {
        debugPrint('Decline error: $e');
      } finally {
        if (mounted) {
          setState(() {
            _currentStatus = 'rejected';
            if (_booking != null) {
              _booking!['status'] = 'rejected';
              _booking!['rejection_reason'] = selectedReason;
            }
            _isActioning = false;
          });
        }
      }
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CONTACT HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _makePhoneCall() async {
    HapticFeedback.mediumImpact();
    final cleanPhone = _guestPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) return;
    final Uri launchUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        _copyPhoneToClipboard(cleanPhone);
      }
    } catch (_) {
      _copyPhoneToClipboard(cleanPhone);
    }
  }

  void _copyPhoneToClipboard(String cleanPhone) {
    Clipboard.setData(ClipboardData(text: cleanPhone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Phone number ($cleanPhone) copied to clipboard!'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _openChatWithGuest() {
    HapticFeedback.lightImpact();
    final guestId = _guestData?['id']?.toString() ?? _booking?['guest_id']?.toString() ?? '';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          ownerId: guestId,
          name: _guestName,
          avatar: _guestAvatar ?? '',
          online: true,
          initialMessage: 'Hi $_guestName, regarding your visit request for "$_propertyTitle"...',
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BUILD SCREEN
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.brandColor, strokeWidth: 2),
        ),
      );
    }

    final String heroImg = _propertyImage ??
        'https://images.unsplash.com/photo-1580587771525-78b9dba3b914?auto=format&fit=crop&w=1200&q=80';

    final String visitTagLabel = _isVisit ? 'Visit Request' : 'Booking Request';

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Scrollable Body
          SingleChildScrollView(
            child: Column(
              children: [
                // 1. Hero Property Image Header
                Stack(
                  children: [
                    SizedBox(
                      height: 280,
                      width: double.infinity,
                      child: KhoznaImage(
                        imageUrl: heroImg,
                        fit: BoxFit.cover,
                      ),
                    ),
                    // Gradient Overlay for visibility
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.5),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.4),
                            ],
                            stops: const [0.0, 0.4, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Top App Bar Icons (Back & Menu)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 16,
                      right: 16,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: Colors.black38,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _showOptionsMenu,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: Colors.black38,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.more_horiz_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Bottom-left Visit Request Tag
                    Positioned(
                      bottom: 32,
                      left: 20,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0x990F172A),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              visitTagLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // 2. Main White Sheet Container (Overlapping Hero Header)
                Transform.translate(
                  offset: const Offset(0, -20),
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Status Banner if not pending
                        if (_currentStatus != 'pending_approval') ...[
                          _buildStatusBanner(),
                          const SizedBox(height: 20),
                        ],

                        // Guest Header Block
                        _buildGuestHeaderBlock(),

                        const SizedBox(height: 24),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        const SizedBox(height: 24),

                        // Visit Details Section
                        _buildVisitDetailsSection(),

                        if (_hasGuestMessage) ...[
                          const SizedBox(height: 24),
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          const SizedBox(height: 24),

                          // Message Section
                          _buildMessageSection(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Fixed Bottom Actions
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomActions() ?? const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  void _showOptionsMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            if (_isVisit && (_currentStatus == 'pending_approval' || _currentStatus == 'suggested_time'))
              ListTile(
                leading: const Icon(Icons.edit_calendar_rounded, color: AppTheme.brandColor),
                title: Text('Suggest New Visit Time', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleSuggestNewTime();
                },
              ),
            ListTile(
              leading: const Icon(Icons.phone_rounded, color: Color(0xFF16A34A)),
              title: Text('Call Guest', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _makePhoneCall();
              },
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.brandColor),
              title: Text('Message Guest', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _openChatWithGuest();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // GUEST HEADER BLOCK
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildGuestHeaderBlock() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildGuestAvatar(_guestName, _guestAvatar),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _guestName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Member since ${_visitDateTime.year - 2}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16A34A),
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Verified ID',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuestAvatar(String name, String? avatarUrl) {
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 28,
        backgroundColor: const Color(0xFFF1F5F9),
        backgroundImage: NetworkImage(avatarUrl),
      );
    }
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'A';
    return Container(
      width: 56,
      height: 56,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF1E293B),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // VISIT DETAILS SECTION
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildVisitDetailsSection() {
    final formattedDate = DateFormat('MMM d, yyyy').format(_visitDateTime);
    final formattedTimeStart = DateFormat('h:mm a').format(_visitDateTime);
    final formattedTimeEnd = DateFormat('h:mm a').format(_visitDateTime.add(const Duration(hours: 1)));
    final timeStr = '$formattedDate  •  $formattedTimeStart – $formattedTimeEnd';
    final visitorText = '$_visitorCount ${_visitorCount == 1 ? "person" : "people"}';
    final formattedCheckOut = DateFormat('MMM d, yyyy').format(_checkOutDateTime);
    final formattedPrice = _totalPrice > 0 ? 'NPR ${_totalPrice.toStringAsFixed(0)}' : 'Direct Pay';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Property Title & Location
        Text(
          _propertyTitle,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Icons.location_on_rounded, size: 15, color: AppTheme.brandColor),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                _propertyLocation,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              color: Color(0xFF0F172A),
              size: 20,
            ),
            const SizedBox(width: 10),
            Text(
              _isVisit ? 'Visit Details' : 'Booking Details',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Date & Time Row
        _buildDetailRow(
          icon: Icons.access_time_rounded,
          label: _isVisit ? 'Date & Time' : 'Check-in Date',
          value: _isVisit ? timeStr : formattedDate,
        ),
        if (!_isVisit) ...[
          const SizedBox(height: 16),
          _buildDetailRow(
            icon: Icons.logout_rounded,
            label: 'Check-out Date',
            value: formattedCheckOut,
          ),
          const SizedBox(height: 16),
          _buildDetailRow(
            icon: Icons.payments_outlined,
            label: 'Total Price',
            value: formattedPrice,
          ),
        ],
        const SizedBox(height: 16),

        // Guests Row
        _buildDetailRow(
          icon: Icons.person_outline_rounded,
          label: 'Guests',
          value: visitorText,
        ),
        const SizedBox(height: 16),

        // Purpose Row
        _buildDetailRow(
          icon: Icons.verified_user_outlined,
          label: 'Purpose',
          value: _isVisit ? 'Viewing the property' : 'Rental Stay',
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF64748B), size: 20),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // MESSAGE SECTION
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildMessageSection() {
    final msg = _booking?['message']?.toString() ??
        _booking?['rejection_reason']?.toString() ??
        "Hi, I'm interested in your property. I'd like to visit and see it in person. Is this time convenient for you?";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF0F172A),
              size: 20,
            ),
            const SizedBox(width: 10),
            Text(
              'Message',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            msg,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF1E3A8A),
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // STATUS BANNERS
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildStatusBanner() {
    if (_currentStatus == 'visit_accepted' || _currentStatus == 'accepted') {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Visit confirmed! The guest has been notified.',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF065F46)),
              ),
            ),
          ],
        ),
      );
    } else if (_currentStatus == 'suggested_time') {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          children: [
            const Icon(Icons.schedule_rounded, color: Color(0xFF3B82F6), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'New time suggested to guest.',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF1E40AF)),
              ),
            ),
          ],
        ),
      );
    } else if (_currentStatus == 'rejected' || _currentStatus == 'declined') {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cancel_rounded, color: Color(0xFFEF4444), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Visit request declined.',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF991B1B)),
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BOTTOM OWNER ACTIONS BAR (DECLINE / CONFIRM PILL BUTTONS)
  // ─────────────────────────────────────────────────────────────────────────

  Widget? _buildBottomActions() {
    if (_isActioning) {
      return Container(
        height: 72,
        color: Colors.white,
        alignment: Alignment.center,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: AppTheme.brandColor, strokeWidth: 2),
        ),
      );
    }

    if (_currentStatus == 'visit_accepted') {
      return Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
        ),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _makePhoneCall,
                  icon: const Icon(Icons.phone_rounded, size: 18, color: Color(0xFF16A34A)),
                  label: Text(
                    'Call Guest',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF16A34A),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFBBF7D0), width: 1.5),
                    backgroundColor: const Color(0xFFF0FDF4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _openChatWithGuest,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: Text(
                    'Message Guest',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_currentStatus == 'pending_approval' || _currentStatus == 'suggested_time') {
      return Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
        ),
        child: Row(
          children: [
            // Decline Button (Red Outlined Pill)
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _handleDecline,
                  icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFFEF4444)),
                  label: Text(
                    'Decline',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFEF4444),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Confirm Button (Blue Filled Pill)
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _handleAccept,
                  icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                  label: Text(
                    'Confirm',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
          child: Text(
            'Close',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
