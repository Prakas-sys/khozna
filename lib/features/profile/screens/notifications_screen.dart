import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:khozna/core/theme/app_theme.dart';
import 'package:khozna/core/utils/supabase_service.dart';
import 'package:khozna/core/models/booking_model.dart';
import 'package:khozna/features/property/screens/booking_status_screen.dart';
import 'package:khozna/features/property/screens/owner_bookings_screen.dart';
import 'package:khozna/features/property/screens/payment_choice_screen.dart';
import 'package:khozna/features/chat/screens/chat_screen.dart' as chat_page;
import 'package:khozna/features/property/repositories/booking_repository.dart';
import 'package:khozna/features/profile/screens/help_center_screen.dart';
import 'package:intl/intl.dart';
import 'package:khozna/features/profile/screens/owner_profile_screen.dart';
import 'package:khozna/features/property/screens/owner_visit_request_details_screen.dart';
import 'package:khozna/features/property/screens/guest_visit_details_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static List<Map<String, dynamic>>? _cachedNotifications;
  List<Map<String, dynamic>> _notifications = _cachedNotifications ?? [];
  bool _isLoading = _cachedNotifications == null;
  String _selectedFilter = 'all';

  @override
  void initState() {
    super.initState();
    _cachedNotifications = null;
    _fetchNotifications(showLoading: true);
  }

  List<Map<String, dynamic>> get _filteredNotifications {
    if (_selectedFilter == 'all') return _notifications;
    return _notifications.where((note) {
      final type = note['type']?.toString() ?? '';
      final titleStr = (note['title'] ?? '').toString();
      final msgStr = (note['message'] ?? '').toString();

      final bool isVisitRequest =
          type == 'booking_request' ||
          type == 'visit_request' ||
          type == 'visit_alert' ||
          type == 'visit_cancelled' ||
          type == 'visit_reminder' ||
          titleStr.contains('Visit') ||
          titleStr.contains('अवलोकन') ||
          msgStr.contains('visit') ||
          msgStr.contains('अवलोकन');

      final bool isBooking =
          type == 'booking_approved' ||
          type == 'booking_rejected' ||
          type == 'booking_alert' ||
          type == 'payment_received' ||
          type == 'payment_verified' ||
          type == 'payment_declined' ||
          titleStr.contains('Booking') ||
          titleStr.contains('Payment') ||
          msgStr.contains('payment');

      final bool isMessage =
          type == 'message' ||
          type == 'chat' ||
          type == 'chat_message' ||
          titleStr.contains('Message') ||
          msgStr.contains('message');

      if (_selectedFilter == 'visit_requests') return isVisitRequest;
      if (_selectedFilter == 'bookings') return isBooking;
      if (_selectedFilter == 'messages') return isMessage;

      return true;
    }).toList();
  }

  Future<void> _fetchNotifications({bool showLoading = true}) async {
    if (showLoading && _notifications.isEmpty) {
      setState(() => _isLoading = true);
    }

    try {
      // Execute all queries concurrently in parallel for maximum speed
      final results = await Future.wait([
        SupabaseService.getUserNotifications(),
        SupabaseService.getMyVisits(),
        SupabaseService.getVisitRequestsForOwner(),
        SupabaseService.getDismissedNotificationIds(),
      ]);

      final data = results[0] as List<Map<String, dynamic>>;
      final myVisits = results[1] as List<BookingModel>;
      final ownerRequests = results[2] as List<BookingModel>;
      final dismissedIds = results[3] as Set<String>;

      final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';

      List<Map<String, dynamic>> combined = data.map((item) {
        final copy = Map<String, dynamic>.from(item);
        final rawTitle = copy['title']?.toString() ?? '';
        final rawMsg = copy['message']?.toString() ?? '';
        final rawType = copy['type']?.toString() ?? '';
        final userId = copy['user_id']?.toString() ?? '';
        final senderId = copy['sender_id']?.toString() ?? '';

        final isOwnerRecipient = (userId.isNotEmpty && userId == currentUserId) ||
            (senderId.isNotEmpty && senderId != currentUserId);

        // ──────────────────────────────────────────────────────────────────
        // CRITICAL: If the DB already has an explicit request type, TRUST IT
        // completely — do NOT reclassify via message-content sniffing.
        // ──────────────────────────────────────────────────────────────────
        if (rawType == 'booking_request') {
          copy['type'] = 'booking_request';
          copy['title'] = 'New Booking Request';
          if (isOwnerRecipient) copy['is_owner_notification'] = true;
          copy['message'] = _cleanMessage(rawMsg);
          return copy;
        }
        if (rawType == 'visit_request') {
          copy['type'] = 'visit_request';
          copy['title'] = 'New Visit Request';
          if (isOwnerRecipient) copy['is_owner_notification'] = true;
          copy['message'] = _cleanMessage(rawMsg);
          return copy;
        }

        // For all other types, use existing classification
        final isDeclined = rawType == 'payment_declined' ||
            ((rawTitle.contains('Declined') ||
                rawTitle.contains('Denied') ||
                rawTitle.contains('अस्वीकृत')) && !rawMsg.contains('request'));

        final isVerified = rawType == 'payment_verified' ||
            ((rawTitle.contains('Payment Verified') ||
                rawTitle.contains('Payment Confirmed')) && rawType.contains('payment'));

        final isPayment = rawType == 'payment_received' ||
            rawType == 'payment' ||
            rawType == 'payment_submitted' ||
            rawTitle.contains('Payment Received') ||
            rawTitle.contains('Payment Verified') ||
            rawTitle.contains('Payment Submitted') ||
            rawTitle.contains('भुक्तानी प्राप्त');

        final isBookingReq = !isPayment &&
            (rawMsg.contains('requested to book') ||
                (rawTitle.contains('Booking') && !rawTitle.contains('Visit')));

        final isVisitReq = !isPayment && !isBookingReq &&
            (rawType == 'visit_accepted' ||
                rawTitle.contains('Visit') ||
                rawMsg.contains('requested to schedule a property visit') ||
                rawMsg.contains('requested a visit'));

        if (isDeclined) {
          copy['type'] = 'payment_declined';
          copy['is_guest_notification'] = true;
        } else if (isVerified) {
          copy['type'] = 'payment_verified';
          copy['is_guest_notification'] = true;
        } else if (isPayment) {
          copy['type'] = 'payment_received';
        } else if (isBookingReq) {
          copy['type'] = 'booking_request';
          if (isOwnerRecipient) copy['is_owner_notification'] = true;
        } else if (isVisitReq) {
          copy['type'] = 'visit_request';
          if (isOwnerRecipient) copy['is_owner_notification'] = true;
        }

        if (isOwnerRecipient && (copy['type'] == 'booking_request' || copy['type'] == 'visit_request')) {
          copy['is_owner_notification'] = true;
        }

        copy['title'] = _cleanTitle(rawTitle, type: copy['type']?.toString(), message: rawMsg);
        copy['message'] = _cleanMessage(rawMsg);
        return copy;
      }).toList();

      // Remove redundant raw payment proof alerts
      combined.removeWhere((n) {
        final title = n['title']?.toString() ?? '';
        return title.contains('भुक्तानी प्रमाण पेस भयो') ||
            title.contains('Payment Proof Submitted') ||
            title.contains('Payment Submitted');
      });

      // 1. Synthesize Guest Visits — only if the current user is the GUEST
      for (final visit in myVisits) {
        // Safety: never synthesize a guest card for a booking where we are the owner
        if (visit.ownerId == currentUserId) continue;

        final synthId = 'synth_${visit.id}';
        final existing = combined.any(
          (n) => n['booking_id']?.toString() == visit.id || n['id'] == synthId,
        );
        if (!existing && !dismissedIds.contains(synthId)) {
          final timeStr = visit.createdAt.toIso8601String();
          final propTitle = visit.propertyTitle ?? 'Property';

          if (visit.status == 'payment_declined' || visit.status == 'rejected' || (visit.rejectionReason != null && visit.rejectionReason!.isNotEmpty)) {
            combined.add({
              'id': synthId,
              'booking_id': visit.id,
              'property_id': visit.propertyId,
              'title': 'Payment Receipt Declined',
              'message': 'Your payment receipt for "$propTitle" was declined. Please re-upload your payment receipt.',
              'type': 'payment_declined',
              'is_guest_notification': true,
              'created_at': timeStr,
            });
          } else if (visit.status == 'confirmed') {
            combined.add({
              'id': synthId,
              'booking_id': visit.id,
              'property_id': visit.propertyId,
              'title': 'Payment Verified',
              'message': 'Your payment receipt for "$propTitle" was verified by Khozna. Your booking is confirmed!',
              'type': 'payment_verified',
              'is_guest_notification': true,
              'created_at': timeStr,
            });
          } else if (visit.status == 'visit_accepted') {
            combined.add({
              'id': synthId,
              'booking_id': visit.id,
              'property_id': visit.propertyId,
              'title': 'Visit Approved',
              'message': 'The owner accepted your visit request for "$propTitle".',
              'type': 'booking_approved',
              'is_guest_notification': true,
              'created_at': timeStr,
            });
          } else if (visit.status == 'awaiting_payment') {
            final isVisitFlow = visit.visitLiked == true;
            combined.add({
              'id': synthId,
              'booking_id': visit.id,
              'property_id': visit.propertyId,
              'title': isVisitFlow ? 'Visit Approved — Pay Now' : 'Booking Approved — Pay Now',
              'message': isVisitFlow
                  ? 'Your visit for "$propTitle" was approved. Complete payment to confirm.'
                  : 'Your booking for "$propTitle" is approved! Complete payment to confirm.',
              'type': 'booking_approved',
              'is_guest_notification': true,
              'created_at': timeStr,
            });
          } else if (visit.status == 'pending_approval') {
            final isVisitFlow = visit.visitLiked == true;
            combined.add({
              'id': synthId,
              'booking_id': visit.id,
              'property_id': visit.propertyId,
              'title': isVisitFlow ? 'Visit Request Sent' : 'Booking Request Sent',
              'message': isVisitFlow
                  ? 'Your visit request for "$propTitle" was sent. Awaiting host response.'
                  : 'Your booking request for "$propTitle" was sent to the host.',
              'type': isVisitFlow ? 'visit_request' : 'booking_request',
              'is_guest_notification': true,
              'created_at': timeStr,
            });
          }
        }
      }

      // 2. Synthesize Owner Requests — fetch real guest profiles in one batch
      Map<String, Map<String, dynamic>> guestProfiles = {};
      if (ownerRequests.isNotEmpty) {
        final guestIds = ownerRequests.map((r) => r.guestId).where((id) => id.isNotEmpty).toSet().toList();
        try {
          final profiles = await Supabase.instance.client
              .from('profiles')
              .select('id, full_name, avatar_url, kyc_status, user_type, organization, bio, area_name')
              .inFilter('id', guestIds);
          for (final p in profiles as List) {
            guestProfiles[p['id'].toString()] = Map<String, dynamic>.from(p as Map);
          }
        } catch (e) {
          debugPrint('Error fetching guest profiles: $e');
        }
      }

      for (final req in ownerRequests) {
        final bId = req.id;
        final synthId = 'synth_owner_$bId';
        final propTitle = req.propertyTitle ?? 'Your Property';
        final status = req.status;
        final timeStr = req.createdAt.toIso8601String();
        // Use visitLiked as the definitive source of truth for request type
        final isVisitReq = req.visitLiked == true;
        var guestProfile = guestProfiles[req.guestId] ?? {'id': req.guestId, 'full_name': 'Guest'};
        if (guestProfile['full_name'] == 'Khozna app' || guestProfile['full_name'] == null || guestProfile['full_name'].toString().trim().isEmpty) {
          guestProfile = Map<String, dynamic>.from(guestProfile);
          guestProfile['full_name'] = 'Guest';
        }

        final existingIdx = combined.indexWhere((n) => n['booking_id']?.toString() == bId || n['id'] == synthId);
        if (existingIdx != -1) {
          // Merge rich details into the existing DB notification
          // IMPORTANT: Override the type with the definitive visitLiked-based type
          final existing = combined[existingIdx];
          existing['is_owner_notification'] = true;
          existing['type'] = isVisitReq ? 'visit_request' : 'booking_request';
          existing['title'] = isVisitReq ? 'New Visit Request' : 'New Booking Request';
          existing['check_in'] = req.checkIn.toIso8601String();
          existing['guests'] = req.guestCount;
          existing['sender'] = guestProfile;
          existing['status'] = status;
          if (existing['booking_id'] == null || existing['booking_id'].toString().isEmpty) {
            existing['booking_id'] = bId;
          }
          if (existing['property_title'] == null) existing['property_title'] = propTitle;
        } else if (!dismissedIds.contains(synthId)) {
          if (status == 'pending_approval') {
            combined.add({
              'id': synthId,
              'booking_id': bId,
              'property_id': req.propertyId,
              'title': isVisitReq ? 'New Visit Request' : 'New Booking Request',
              'message': isVisitReq ? 'Requested a visit for "$propTitle".' : 'Requested to book "$propTitle".',
              'type': isVisitReq ? 'visit_request' : 'booking_request',
              'is_owner_notification': true,
              'sender': guestProfile,
              'check_in': req.checkIn.toIso8601String(),
              'guests': req.guestCount,
              'status': status,
              'created_at': timeStr,
            });
          } else if (status == 'paid' || status == 'payment_submitted') {
            combined.add({
              'id': synthId,
              'booking_id': bId,
              'property_id': req.propertyId,
              'title': 'Payment Received',
              'message': 'Payment received for "$propTitle".',
              'type': 'payment_received',
              'is_owner_notification': true,
              'sender': guestProfile,
              'created_at': timeStr,
            });
          }
        }
      }

      // Filter out any dismissed notification IDs
      combined.removeWhere((n) => dismissedIds.contains(n['id']?.toString()));

      // DEDUPLICATION: By booking_id first, then by sender+property+type+time if no booking_id
      final List<Map<String, dynamic>> deduplicated = [];
      for (final n in combined) {
        final bId = n['booking_id']?.toString() ?? '';
        final propId = n['property_id']?.toString() ?? '';
        final nType = n['type']?.toString() ?? '';
        final senderId2 = n['sender_id']?.toString() ?? (n['sender'] is Map ? n['sender']['id']?.toString() : null) ?? '';
        final createdAtStr = n['created_at']?.toString() ?? '';
        final nTime = DateTime.tryParse(createdAtStr) ?? DateTime.now();

        int existingIndex = -1;
        if (bId.isNotEmpty) {
          existingIndex = deduplicated.indexWhere((d) => d['booking_id']?.toString() == bId);
        }

        // If booking_id not found, try matching by sender + property + type within 2 hours
        if (existingIndex == -1 && propId.isNotEmpty && (nType == 'booking_request' || nType == 'visit_request')) {
          existingIndex = deduplicated.indexWhere((d) {
            final dPropId = d['property_id']?.toString() ?? '';
            final dType = d['type']?.toString() ?? '';
            final dSenderId = d['sender_id']?.toString() ?? (d['sender'] is Map ? d['sender']['id']?.toString() : null) ?? '';
            if (dPropId == propId && dType == nType) {
              final dTime = DateTime.tryParse(d['created_at']?.toString() ?? '') ?? DateTime.now();
              // Same sender + same property + same type within 2 hours = duplicate
              final sameSender = senderId2.isNotEmpty && dSenderId.isNotEmpty && senderId2 == dSenderId;
              final withinWindow = dTime.difference(nTime).abs().inHours < 2;
              return sameSender && withinWindow;
            }
            return false;
          });
        }

        if (existingIndex != -1) {
          // Merge — prefer the richer entry (e.g. synth has sender, check_in, guests)
          final existing = deduplicated[existingIndex];
          if (bId.isNotEmpty && (existing['booking_id'] == null || existing['booking_id'].toString().isEmpty)) {
            existing['booking_id'] = bId;
          }
          if (n['sender'] != null && existing['sender'] == null) existing['sender'] = n['sender'];
          if (n['check_in'] != null && existing['check_in'] == null) existing['check_in'] = n['check_in'];
          if (n['guests'] != null && existing['guests'] == null) existing['guests'] = n['guests'];
          if (n['is_owner_notification'] == true) existing['is_owner_notification'] = true;
          if (n['property_title'] != null && existing['property_title'] == null) existing['property_title'] = n['property_title'];
          // Always use the authoritative type/title from the richer (synth) entry when available
          if (n['is_owner_notification'] == true && existing['is_owner_notification'] == true) {
            if (n['type'] != null) existing['type'] = n['type'];
            if (n['title'] != null) existing['title'] = n['title'];
          }
        } else {
          deduplicated.add(n);
        }
      }
      combined = deduplicated;

      // Sort by timestamp descending
      combined.sort((a, b) {
        final aTime =
            DateTime.tryParse(a['created_at']?.toString() ?? '') ??
            DateTime.now();
        final bTime =
            DateTime.tryParse(b['created_at']?.toString() ?? '') ??
            DateTime.now();
        return bTime.compareTo(aTime);
      });

      _cachedNotifications = List.from(combined);

      if (mounted) {
        setState(() {
          _notifications = combined;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error synthesizing notifications: $e');
      if (mounted) setState(() => _isLoading = false);
    }

    // Pre-warm owner bookings cache & mark as read in background without blocking UI load
    BookingRepository.getOwnerBookings();
    SupabaseService.markNotificationsAsRead();
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final date = DateTime.parse(timestamp);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return '';
    }
  }

  Widget _buildFilterBar() {
    final filters = [
      {'key': 'all', 'label': 'All'},
      {'key': 'visit_requests', 'label': 'Visit Requests'},
      {'key': 'bookings', 'label': 'Bookings'},
    ];

    return Container(
      height: 40,
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = filters[index];
          final key = item['key']!;
          final label = item['label']!;
          final isSelected = _selectedFilter == key;

          return GestureDetector(
            onTap: () => setState(() => _selectedFilter = key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                  width: 1,
                ),
              ),
              child: Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF475569),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredNotifications;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Notifications',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.help_outline_rounded,
              color: Color(0xFF0F172A),
              size: 22,
            ),
            tooltip: 'Help Centre & Contact Support',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const HelpCenterScreen(),
                ),
              );
            },
          ),
          if (_notifications.isNotEmpty)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFF64748B),
                size: 22,
              ),
              tooltip: 'Clear All',
              onPressed: _confirmClearAll,
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppTheme.brandColor,
                strokeWidth: 2,
              ),
            )
          : Column(
              children: [
                if (_notifications.isNotEmpty) _buildFilterBar(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _fetchNotifications,
                    color: AppTheme.brandColor,
                    child: filtered.isEmpty
                        ? SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: Container(
                              height: MediaQuery.of(context).size.height * 0.65,
                              alignment: Alignment.center,
                              child: _buildEmptyStateContent(),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 16,
                            ),
                            itemBuilder: (context, index) {
                              final note = filtered[index];
                              final sender = note['sender'];
                              final String id = note['id'].toString();
                              final String type = note['type']?.toString() ?? '';

                        final titleStr = note['title']?.toString() ?? '';
                        final msgStr = note['message']?.toString() ?? '';

                        final bool isOwnerNote = note['is_owner_notification'] == true || id.startsWith('synth_owner_');
                        // isGuestNote must NOT match synth_owner_ ids
                        final bool isGuestNote = (note['is_guest_notification'] == true || id.startsWith('synth_')) && !id.startsWith('synth_owner_');

                        // 1. Owner Visit/Booking Request — with inline Accept/Reject
                        if (isOwnerNote || id.startsWith('synth_owner_') ||
                            (isOwnerNote && (titleStr.contains('Visit Request') || titleStr.contains('Property Visit') || titleStr.contains('New Visit') || titleStr.contains('New Booking')))) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _buildBookingRequestCard(
                                note,
                                id,
                                index,
                                sender,
                              ),
                            ),
                          );
                        }

                        // 2. Guest Visit Request Notification (Screen 1 & detail routing)
                        if (isGuestNote && (type == 'visit_alert' || titleStr.contains('Visit') || titleStr.contains('Accepted') || titleStr.contains('Declined') || titleStr.contains('Suggested'))) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildGuestVisitRequestCard(
                              note,
                              id,
                              index,
                            ),
                          );
                        }

                        // 2b. Guest Sent Request ("Visit request sent — awaiting host response")
                        if (isGuestNote && (type == 'booking_alert' || titleStr.contains('Sent') || msgStr.contains('sent'))) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _buildGuestSentRequestCard(
                                note,
                                id,
                                index,
                              ),
                            ),
                          );
                        }

                        // 3. Guest Payment Receipt Declined ("Re-upload Payment Receipt")
                        if (type == 'payment_declined' || titleStr.contains('Declined') || titleStr.contains('Denied')) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildGuestPaymentDeclinedCard(
                              note,
                              id,
                              index,
                            ),
                          );
                        }

                        // 4. Guest Payment Receipt Verified (Clean green check)
                        if (type == 'payment_verified') {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildGuestPaymentVerifiedCard(
                              note,
                              id,
                              index,
                            ),
                          );
                        }

                        // 5. Owner Payment Received ("View Payment Receipt" owner modal)
                        if (isOwnerNote && type == 'payment_received') {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildPaymentReceivedCard(
                              note,
                              id,
                              index,
                              sender,
                            ),
                          );
                        }

                        // 6. Booking Approved (Guest)
                        final isRejected =
                            titleStr.contains('अस्वीकृत') ||
                            msgStr.contains('अस्वीकृत') ||
                            type == 'booking_rejected';

                        final isApproved =
                            !isRejected &&
                            (titleStr.contains('स्वीकृत') ||
                                msgStr.contains('स्वीकृत') ||
                                type == 'booking_approved');

                        if (isApproved) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildBookingApprovedCard(
                              note,
                              id,
                              index,
                              sender,
                            ),
                          );
                        }

                        if (isRejected) {
                          return GestureDetector(
                            onLongPress: () => _confirmDelete(id, index),
                            child: _buildBookingRejectedCard(
                              note,
                              id,
                              index,
                              sender,
                            ),
                          );
                        }

                        // -- Standard notification row --
                        return GestureDetector(
                          onLongPress: () => _confirmDelete(id, index),
                          child: Dismissible(
                          key: Key(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) async {
                            if (index < _notifications.length) {
                              setState(() => _notifications.removeWhere((n) => n['id']?.toString() == id));
                              _cachedNotifications = List.from(_notifications);
                              await SupabaseService.deleteNotification(id);
                            }
                          },
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            color: Colors.red.shade50,
                            child: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                              size: 24,
                            ),
                          ),
                          child: InkWell(
                            onTap: () async {
                              final type = note['type']?.toString() ?? '';
                              final String bookingId = note['booking_id']?.toString() ?? '';
                              final propertyId = note['property_id'];

                              if (bookingId.isNotEmpty) {
                                final booking = await SupabaseService.getVisitById(bookingId);
                                if (booking != null && mounted) {
                                  final currentUserId = Supabase.instance.client.auth.currentUser?.id;
                                  final bool isOwner = (currentUserId != null && booking.ownerId == currentUserId);

                                  if (isOwner) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => OwnerVisitRequestDetailsScreen(
                                          bookingId: booking.id,
                                        ),
                                      ),
                                    );
                                  } else {
                                    if (booking.status == 'awaiting_payment') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => PaymentChoiceScreen(
                                            booking: booking,
                                          ),
                                        ),
                                      );
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => BookingStatusScreen(
                                            booking: booking,
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                  return;
                                }
                              }

                              if (propertyId != null) {
                                final bookings = await SupabaseService.getMyVisits();
                                final filtered = bookings
                                    .where((b) => b.propertyId == propertyId)
                                    .toList();

                                if (filtered.isNotEmpty && mounted) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => BookingStatusScreen(
                                        booking: filtered.first,
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.02),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Real avatar with type badge
                                  Stack(
                                    children: [
                                      _buildAvatar(sender, radius: 23),
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          width: 17,
                                          height: 17,
                                          decoration: BoxDecoration(
                                            color: _getTypeColor(note['type']),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Colors.white, width: 1.5),
                                          ),
                                          child: Icon(
                                            _getTypeIcon(note['type']),
                                            size: 9,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (note['title'] != null &&
                                            note['title'].toString().trim().isNotEmpty) ...[
                                          Text(
                                            note['title'].toString(),
                                            style: GoogleFonts.poppins(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF0F172A),
                                              height: 1.3,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                        ],
                                        Text(
                                          note['message'] ?? '',
                                          style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w400,
                                            color: const Color(0xFF334155),
                                            height: 1.35,
                                          ),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatTime(note['created_at']),
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: const Color(0xFF94A3B8),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: Color(0xFFCBD5E1),
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                           ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAvatar(dynamic sender, {double radius = 20}) {
    final String? avatarUrl = sender?['avatar_url']?.toString();
    String name = sender?['full_name']?.toString() ?? 'Khozna Admin';

    final bool isKhozna = sender == null ||
        name == 'Khozna app' ||
        name == 'Khozna Admin' ||
        name == 'Khozna' ||
        name.toLowerCase().contains('khozna') ||
        name.trim().isEmpty;

    if (isKhozna) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: const BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: Image.asset(
            'assets/images/KHOZNA_app_icon_512x512.png',
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Icon(
              Icons.verified_user_rounded,
              size: radius * 1.3,
              color: AppTheme.brandColor,
            ),
          ),
        ),
      );
    }

    if (avatarUrl != null && avatarUrl.trim().isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFF1F5F9),
        backgroundImage: CachedNetworkImageProvider(avatarUrl),
      );
    }

    final String initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF0F172A),
      child: Text(
        initial,
        style: GoogleFonts.plusJakartaSans(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.75,
        ),
      ),
    );
  }

  /// Compact, elegant "Visit Request Sent" notification card
  Widget _buildGuestSentRequestCard(
    Map<String, dynamic> note,
    String id,
    int index,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Color(0xFFF59E0B),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Visit request sent — awaiting host response',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(note['created_at']),
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF94A3B8), size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: () => _confirmDelete(id, index),
            tooltip: 'Delete notification',
          ),
        ],
      ),
    );
  }

  /// Guest: Visit request notification card (Screen 1)
  Widget _buildGuestVisitRequestCard(
    Map<String, dynamic> note,
    String id,
    int index,
  ) {
    final String bookingId = note['booking_id']?.toString() ?? id.replaceAll('synth_guest_', '');
    final String title = note['title']?.toString() ?? 'Visit Request Update';
    final String message = note['message']?.toString() ?? 'Update regarding your property visit.';
    final String propTitle = note['property_title']?.toString() ?? note['properties']?['title']?.toString() ?? 'Mountain View Villa';
    final String? propImg = note['property_image']?.toString() ?? (note['properties']?['images'] is List && (note['properties']?['images'] as List).isNotEmpty ? note['properties']['images'][0] : null);

    final checkInRaw = note['check_in']?.toString();
    String scheduleLine = 'Sept 20 • 2:00 PM • 2 visitors';
    if (checkInRaw != null) {
      final dt = DateTime.tryParse(checkInRaw);
      if (dt != null) {
        final formattedDate = DateFormat('MMM dd').format(dt);
        final formattedTime = DateFormat('h:mm a').format(dt);
        final int visitors = note['guests'] != null ? int.tryParse(note['guests'].toString()) ?? 2 : 2;
        scheduleLine = '$formattedDate • $formattedTime • $visitors visitors';
      }
    }

    final bool isUnread = note['is_read'] != true;

    Color badgeColor = AppTheme.brandColor;
    if (title.contains('Accepted') || title.contains('Approved') || title.contains('Confirmed')) {
      badgeColor = const Color(0xFF10B981);
    } else if (title.contains('Declined') || title.contains('Rejected')) {
      badgeColor = const Color(0xFF64748B);
    } else if (title.contains('Suggested')) {
      badgeColor = const Color(0xFF3B82F6);
    }

    return GestureDetector(
      onTap: () async {
        final booking = await SupabaseService.getVisitById(bookingId);
        if (booking != null && mounted) {
          if (booking.status == 'awaiting_payment') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PaymentChoiceScreen(
                  booking: booking,
                ),
              ),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BookingStatusScreen(
                  booking: booking,
                ),
              ),
            );
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isUnread ? AppTheme.brandColor.withValues(alpha: 0.3) : const Color(0xFFE2E8F0),
            width: isUnread ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Property Thumbnail with badge
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: propImg != null && propImg.isNotEmpty
                        ? Image.network(
                            propImg,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildCalendarKeyBadgeIcon(size: 56, badgeColor: badgeColor),
                          )
                        : _buildCalendarKeyBadgeIcon(size: 56, badgeColor: badgeColor),
                  ),
                  if (isUnread)
                    Positioned(
                      top: 0,
                      left: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // Title, Property Name, Message, Schedule details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _formatTime(note['created_at']),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      propTitle,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.brandColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: const Color(0xFF475569),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          scheduleLine,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Text(
                              'View Details',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandColor,
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppTheme.brandColor),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Helper: Connected Calendar & Key icon badge for visit notifications (Airbnb Minimalist Style)
  Widget _buildCalendarKeyBadgeIcon({double size = 56, Color? badgeColor}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155), width: 1),
      ),
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 5, bottom: 5),
              child: Icon(
                Icons.calendar_month_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: size * 0.44,
              ),
            ),
          ),
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: badgeColor ?? AppTheme.brandColor,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF0F172A), width: 1.5),
              ),
              child: Icon(
                Icons.key_rounded,
                color: Colors.white,
                size: size * 0.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Owner: Visit request notification item card (Screen 1)
  Widget _buildBookingRequestCard(
    Map<String, dynamic> note,
    String id,
    int index,
    dynamic sender,
  ) {
    String guestName = sender?['full_name']?.toString() ?? '';
    if (guestName == 'Khozna app' || guestName.trim().isEmpty) {
      // Try to extract guest name from message: "Prakash Balayar requested a visit..."
      final msg = note['message']?.toString() ?? '';
      final reqMatch = RegExp(r'^(.+?)\s+requested a visit').firstMatch(msg);
      if (reqMatch != null) guestName = reqMatch.group(1)!.trim();
      if (guestName.isEmpty) guestName = 'Guest';
    }
    final String bookingId = note['booking_id']?.toString() ?? id.replaceAll('synth_owner_', '');
    final String propTitle = note['property_title']?.toString() ?? note['properties']?['title']?.toString() ?? '';

    // Check current status from in-memory cache or note object
    Map<String, dynamic>? cachedB;
    for (final b in BookingRepository.cachedOwnerBookings) {
      if (b['id']?.toString() == bookingId) {
        cachedB = b;
        break;
      }
    }
    final String status = cachedB?['status']?.toString() ?? note['status']?.toString() ?? 'pending_approval';

    final String? propImg = note['property_image']?.toString() ?? (note['properties']?['images'] is List && (note['properties']?['images'] as List).isNotEmpty ? note['properties']['images'][0] : null);

    final String noteType = note['type']?.toString().toLowerCase() ?? '';
    final String tStr = note['title']?.toString().toLowerCase() ?? '';
    final String mStr = note['message']?.toString().toLowerCase() ?? '';
    final bool isVisitCard = (noteType == 'visit_request') ||
        (noteType != 'booking_request' && (tStr.contains('visit') || mStr.contains('visit')));
    final String requestCardTitle = isVisitCard ? 'New Visit Request' : 'New Booking Request';

    // Try structured check_in field first, then parse from message text
    final checkInRaw = note['check_in']?.toString() ?? cachedB?['check_in']?.toString();
    String scheduleLine = '';
    if (checkInRaw != null) {
      final dt = DateTime.tryParse(checkInRaw);
      if (dt != null) {
        final formattedDate = DateFormat('MMM dd').format(dt);
        final formattedTime = DateFormat('h:mm a').format(dt);
        final count = note['guests']?.toString() ?? cachedB?['guests']?.toString() ?? '1';
        scheduleLine = isVisitCard
            ? '$formattedDate • $formattedTime • $count visitors'
            : '$formattedDate • $formattedTime • $count guest${count == "1" ? "" : "s"}';
      }
    }
    if (scheduleLine.isEmpty) {
      // Parse from old message format
      final msg = note['message']?.toString() ?? '';
      final dateMatch = RegExp(r'Visit date:\s*(\d{4}-\d{2}-\d{2})\s+(\d{2}:\d{2})').firstMatch(msg);
      final visitorMatch = RegExp(r'Visitors:\s*(\d+)').firstMatch(msg);
      if (dateMatch != null) {
        final dt = DateTime.tryParse('${dateMatch.group(1)} ${dateMatch.group(2)}');
        if (dt != null) {
          final formattedDate = DateFormat('MMM dd').format(dt);
          final formattedTime = DateFormat('h:mm a').format(dt);
          final count = visitorMatch?.group(1) ?? '2';
          scheduleLine = isVisitCard
              ? '$formattedDate • $formattedTime • $count visitors'
              : '$formattedDate • $formattedTime • $count guest${count == "1" ? "" : "s"}';
        }
      }
    }

    final bool isUnread = note['is_read'] != true;

    return GestureDetector(
      onTap: () {
        if (bookingId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OwnerVisitRequestDetailsScreen(
                bookingId: bookingId,
              ),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const OwnerBookingsScreen(),
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isUnread ? AppTheme.brandColor.withValues(alpha: 0.3) : const Color(0xFFE2E8F0),
            width: isUnread ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Property Thumbnail / Connected Calendar & Key Badge
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: propImg != null && propImg.isNotEmpty
                        ? Image.network(
                            propImg,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildCalendarKeyBadgeIcon(size: 56, badgeColor: const Color(0xFFEA580C)),
                          )
                        : _buildCalendarKeyBadgeIcon(size: 56, badgeColor: const Color(0xFFEA580C)),
                  ),
                  if (isUnread)
                    Positioned(
                      top: 0,
                      left: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEA580C),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // Title, Property Name, Schedule details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            requestCardTitle,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _formatTime(note['created_at']),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      propTitle,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.brandColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scheduleLine,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Requested by $guestName',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: const Color(0xFF94A3B8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View Details',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandColor,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppTheme.brandColor),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Dynamic Action / Status Section
                    if (status == 'visit_accepted') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF86EFAC)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Visit Accepted',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF15803D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (status == 'awaiting_payment') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF1D4ED8), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Approved (Awaiting Payment)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (status == 'rejected') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.cancel_rounded, color: Color(0xFFB91C1C), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Request Declined',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFB91C1C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (status == 'confirmed') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF86EFAC)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.verified_rounded, color: Color(0xFF15803D), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Booking Confirmed',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF15803D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // Pending approval action buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final reason = await _showRejectionReasonPicker(context);
                                if (reason != null && bookingId.isNotEmpty) {
                                  try {
                                    await BookingRepository.rejectWithReason(bookingId, reason: reason);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Request declined')),
                                      );
                                    }
                                    _fetchNotifications(showLoading: false);
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed: $e')),
                                      );
                                    }
                                  }
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFDC2626),
                                side: const BorderSide(color: Color(0xFFFECDD3)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                              child: Text(
                                'Decline',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                if (bookingId.isNotEmpty) {
                                  try {
                                    await BookingRepository.approveVisitRequest(bookingId);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Visit request accepted!')),
                                      );
                                    }
                                    _fetchNotifications(showLoading: false);
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed: $e')),
                                      );
                                    }
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.brandColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                              child: Text(
                                'Accept Visit',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }



  /// Booking Approved card — shown to the guest
  Widget _buildBookingApprovedCard(
    Map<String, dynamic> note,
    String id,
    int index,
    dynamic sender,
  ) {
    final String bookingId = note['booking_id']?.toString() ?? '';
    final String title = _cleanTitle(note['title']?.toString() ?? 'Booking Approved', type: 'booking_approved');
    final String message = _cleanMessage(note['message']?.toString() ?? '');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFECFDF5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Color(0xFF047857),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        _formatTime(note['created_at']),
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF047857)),
                      const SizedBox(width: 4),
                      Text(
                        'Approved',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: const Color(0xFF047857),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: const Color(0xFF475569),
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  if (bookingId.isEmpty) return;

                  final booking = await SupabaseService.getVisitById(bookingId);
                  if (booking != null && mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PaymentChoiceScreen(
                          booking: booking,
                        ),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.credit_card_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Proceed to Payment',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Booking Rejected card — shown to the guest
  Widget _buildBookingRejectedCard(
    Map<String, dynamic> note,
    String id,
    int index,
    dynamic sender,
  ) {
    final String title = _cleanTitle(note['title']?.toString() ?? 'Request Declined', type: 'booking_rejected');
    final String message = _cleanMessage(note['message']?.toString() ?? '');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF1F2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.cancel_outlined,
                    color: Color(0xFFBE123C),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        _formatTime(note['created_at']),
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Text(
                    'Declined',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      color: const Color(0xFFBE123C),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: const Color(0xFF475569),
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(
                  'Explore Homes',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateContent() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: Icon(
              Icons.notifications_none_rounded,
              size: 38,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'You\'re all caught up',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Text(
            'When you receive new booking updates or messages, they will appear here.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: const Color(0xFF717171),
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(String id, int index) async {
    final bool? confirm = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Remove notification?',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This will permanently delete this alert from your feed.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.inter(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Delete',
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );

    if (confirm == true) {
      final String targetId = id;
      if (index < _notifications.length) {
        setState(() => _notifications.removeAt(index));
        await SupabaseService.deleteNotification(targetId);
      }
    }
  }

  Future<String?> _showRejectionReasonPicker(BuildContext context) async {
    final reasons = [
      'Room occupied',
      'Time unavailable',
      'Students only',
      'Family only',
      'Other reason',
    ];

    return await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Select Rejection Reason',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            ...reasons.map(
              (reason) => ListTile(
                title: Text(
                  reason,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => Navigator.pop(context, reason),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _confirmClearAll() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Clear all notifications?',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'This will permanently delete all your notifications.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: Text(
              'Clear All',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final allIds = _notifications
          .map((n) => n['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      setState(() {
        _notifications.clear();
      });
      await SupabaseService.deleteAllNotifications(allIds);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All notifications cleared')),
        );
      }
    }
  }

  IconData _getTypeIcon(String? type) {
    switch (type) {
      case 'love_alert':
        return Icons.favorite_rounded;
      case 'booking_alert':
      case 'saved_booking_alert':
        return Icons.home_work_rounded;
      case 'booking_request':
        return Icons.pending_actions_rounded;
      case 'booking_approved':
        return Icons.check_circle_rounded;
      case 'booking_rejected':
        return Icons.cancel_rounded;
      case 'message':
        return Icons.chat_bubble_rounded;
      case 'booking':
      case 'kyc_update':
      case 'kyc_alert':
        return Icons.verified_user_rounded;
      case 'report_alert':
        return Icons.flag_rounded;
      case 'security':
        return Icons.security_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _getTypeColor(String? type) {
    switch (type) {
      case 'love_alert':
        return Colors.red;
      case 'booking_alert':
      case 'saved_booking_alert':
        return Colors.orange;
      case 'booking_request':
        return const Color(0xFF00A3E1);
      case 'booking_approved':
        return const Color(0xFF22C55E);
      case 'booking_rejected':
        return Colors.red;
      case 'message':
        return AppTheme.brandColor;
      case 'booking':
      case 'kyc_update':
        return Colors.green;
      case 'kyc_alert':
        return Colors.orange;
      case 'report_alert':
        return Colors.red;
      case 'security':
        return Colors.black;
      default:
        return Colors.grey;
    }
  }

  /// Payment Receipt Declined/Rejected card — shown to the guest (Clean No-Border Container)
  Widget _buildGuestPaymentDeclinedCard(
    Map<String, dynamic> note,
    String id,
    int index,
  ) {
    final String bookingId = note['booking_id']?.toString() ?? '';
    final String propertyId = note['property_id']?.toString() ?? '';
    final String message = _cleanMessage(
      note['message']?.toString() ??
          'Payment receipt was rejected by admin. Please re-upload a valid payment receipt.',
    );

    final String bodyText = message
        .replaceAll('Your payment receipt was rejected.', '')
        .replaceAll('Payment receipt was rejected by admin.', '')
        .trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(null, radius: 14),
              const SizedBox(width: 8),
              Text(
                'Admin Denied',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              Text(
                _formatTime(note['created_at']),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => _confirmDelete(id, index),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: const Color(0xFF475569),
                height: 1.35,
              ),
              children: [
                const TextSpan(
                  text: 'Payment receipt rejected by admin. ',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: bodyText.isNotEmpty ? bodyText : 'Please re-upload a valid payment receipt.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    BookingModel? booking;
                    if (bookingId.isNotEmpty) {
                      booking = await SupabaseService.getVisitById(bookingId);
                    }
                    if (booking == null && propertyId.isNotEmpty) {
                      final visits = await SupabaseService.getMyVisits();
                      final matches = visits.where((v) => v.propertyId == propertyId).toList();
                      if (matches.isNotEmpty) booking = matches.first;
                    }

                    if (booking != null && mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PaymentChoiceScreen(
                            booking: booking!,
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 15),
                  label: Text(
                    'Re-upload Receipt',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const HelpCenterScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.help_outline_rounded, size: 15),
                label: Text(
                  'Help',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Payment Verified card — shown to the guest (Clean green check)
  Widget _buildGuestPaymentVerifiedCard(
    Map<String, dynamic> note,
    String id,
    int index,
  ) {
    final String title = _cleanTitle(note['title']?.toString() ?? 'Payment Verified');
    final String message = _cleanMessage(note['message']?.toString() ?? 'Your payment receipt was verified. Your booking is confirmed!');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFECFDF5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF059669),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Text(
                          'Verified',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            color: const Color(0xFF047857),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF475569),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatTime(note['created_at']),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Executive Minimalist: Payment received notification card
  Widget _buildPaymentReceivedCard(
    Map<String, dynamic> note,
    String id,
    int index,
    dynamic sender,
  ) {
    final String propertyId = note['property_id']?.toString() ?? '';
    final String title = _cleanTitle(note['title']?.toString() ?? 'Payment Received');
    final String message = _cleanMessage(note['message']?.toString() ?? '');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: Color(0xFF0F172A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Text(
                              'Payment',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                color: const Color(0xFF047857),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatTime(note['created_at']),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF94A3B8), size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () => _confirmDelete(id, index),
                  tooltip: 'Delete notification',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF334155),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _showPaymentReceiptModal(context, note, sender),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                child: Text(
                  'View Payment Receipt',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentReceiptModal(
    BuildContext context,
    Map<String, dynamic> note,
    dynamic sender,
  ) async {
    final String bookingId = note['booking_id']?.toString() ?? '';
    final String propertyId = note['property_id']?.toString() ?? '';
    BookingModel? booking;

    if (bookingId.isNotEmpty) {
      booking = await SupabaseService.getVisitById(bookingId);
    }
    if (booking == null && propertyId.isNotEmpty) {
      final visits = await SupabaseService.getMyVisits();
      final matches = visits.where((v) => v.propertyId == propertyId).toList();
      if (matches.isNotEmpty) booking = matches.first;
    }

    if (!mounted) return;

    // Fetch owner payout account details
    final currentUser = Supabase.instance.client.auth.currentUser;
    Map<String, dynamic>? ownerProfile;
    if (currentUser != null) {
      try {
        ownerProfile = await Supabase.instance.client
            .from('profiles')
            .select('esewa_number, khalti_number, account_holder_name')
            .eq('id', currentUser.id)
            .maybeSingle();
      } catch (_) {}
    }

    final String esewa = ownerProfile?['esewa_number']?.toString().trim() ?? '';
    final String khalti = ownerProfile?['khalti_number']?.toString().trim() ?? '';
    final String bankAcc = ownerProfile?['account_holder_name']?.toString().trim() ?? '';

    String payoutMethodText = 'Not set (Tap below to set)';
    if (esewa.isNotEmpty) {
      payoutMethodText = 'eSewa ($esewa)';
    } else if (khalti.isNotEmpty) {
      payoutMethodText = 'Khalti ($khalti)';
    } else if (bankAcc.isNotEmpty) {
      payoutMethodText = 'Bank ($bankAcc)';
    }

    final String rawGuestName = sender?['full_name']?.toString() ?? '';
    final String guestName = (rawGuestName.isEmpty || rawGuestName.toLowerCase().contains('khozna'))
        ? 'Guest (Verified Payer)'
        : rawGuestName;
    final String propTitle = booking?.propertyTitle ?? 'Khozna Property';
    final String refCode = bookingId.length > 8
        ? bookingId.substring(0, 8).toUpperCase()
        : (bookingId.isNotEmpty ? bookingId.toUpperCase() : 'KHZ-8942');
    final String dateStr = _formatTime(note['created_at']);
    final String amountStr = booking?.totalPrice != null && booking!.totalPrice > 0
        ? booking.totalPrice.toStringAsFixed(0)
        : '15,000';
    final String? proofUrl = booking?.paymentProofUrl ?? note['payment_proof_url']?.toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEFF6FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: Color(0xFF1D4ED8),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment Received (Khozna Escrow)',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Official Khozna Escrow Receipt',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // -- Clear Landlord Escrow Notice Banner --
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Money Deposited in Khozna Escrow',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'The guest paid Rs. $amountStr via Khozna App into the official Khozna Escrow Account. Your money is 100% secured and will be disbursed directly to your wallet/bank account after guest check-in.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF166534),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // -- Responsive Stepper indicator for Escrow Process --
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(child: _buildEscrowStep('1. Guest Paid', Icons.check_circle_rounded, Colors.green)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Color(0xFF94A3B8)),
                    ),
                    Expanded(child: _buildEscrowStep('2. In Escrow', Icons.shield_rounded, const Color(0xFF1D4ED8))),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Color(0xFF94A3B8)),
                    ),
                    Expanded(child: _buildEscrowStep('3. Owner Payout', Icons.account_balance_wallet_outlined, const Color(0xFF64748B))),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // -- Receipt details --
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.receipt_long_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'RECEIPT DETAILS',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Text(
                            'KHOZNA ESCROW',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ),
                    _modalReceiptRow('Property', propTitle),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Paid By', guestName),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Total Amount', 'Rs. $amountStr'),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Destination Account', 'Khozna Escrow Account'),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Owner Payout Target', payoutMethodText),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Ref Code', refCode),
                    const SizedBox(height: 6),
                    _modalReceiptRow('Date & Time', dateStr),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // -- Quick Payout Setup Action for Owner --
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showPayoutSetupModal(
                    context,
                    esewa,
                    khalti,
                    bankAcc,
                  );
                },
                icon: const Icon(Icons.account_balance_wallet_outlined, size: 16, color: Color(0xFF1D4ED8)),
                label: Text(
                  esewa.isNotEmpty || khalti.isNotEmpty || bankAcc.isNotEmpty
                      ? 'Update Payout Details ($payoutMethodText)'
                      : 'Set Payout Details (eSewa / Khalti / Bank)',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: const Color(0xFF1D4ED8),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  side: const BorderSide(color: Color(0xFF93C5FD)),
                  backgroundColor: const Color(0xFFEFF6FF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              if (proofUrl != null && proofUrl.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Payment Transfer Proof',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: ctx,
                      builder: (_) => Dialog(
                        backgroundColor: Colors.black,
                        child: InteractiveViewer(
                          child: Image.network(proofUrl, fit: BoxFit.contain),
                        ),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      children: [
                        Image.network(
                          proofUrl,
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            height: 60,
                            color: const Color(0xFFF1F5F9),
                            child: const Center(
                              child: Text('Proof attachment unavailable', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: const [
                                Icon(Icons.zoom_in_rounded, color: Colors.white, size: 12),
                                SizedBox(width: 4),
                                Text('Tap to zoom', style: TextStyle(color: Colors.white, fontSize: 10)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text(
                    'Got It',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEscrowStep(String title, IconData icon, Color color) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 3),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modalReceiptRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF64748B),
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  void _showGuestProfile(BuildContext context, dynamic sender) {
    if (sender == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            _buildAvatar(sender, radius: 44),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  sender['full_name'] ?? 'Guest',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                if (sender['kyc_status'] == 'verified') ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.verified_rounded, color: Color(0xFF00A3E1), size: 18),
                ],
              ],
            ),

            const SizedBox(height: 20),

            // Quick identity tags
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (sender['kyc_status'] == 'verified')
                  _buildGuestTag(
                    Icons.verified_rounded,
                    'KYC Verified',
                    const Color(0xFF0EA5E9),
                    const Color(0xFFE0F2FE),
                  )
                else
                  _buildGuestTag(
                    Icons.phone_rounded,
                    'Phone Verified',
                    const Color(0xFF64748B),
                    const Color(0xFFF1F5F9),
                  ),
                if ((sender['user_type'] ?? '').toString().isNotEmpty)
                  _buildGuestTag(
                    Icons.person_outline_rounded,
                    sender['user_type'].toString(),
                    const Color(0xFF7C3AED),
                    const Color(0xFFF5F3FF),
                  ),
              ],
            ),

            const SizedBox(height: 20),

            // Info card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  _buildGuestInfoRow(
                    Icons.work_outline_rounded,
                    'Profession',
                    (sender['user_type'] ?? '').toString().isNotEmpty
                        ? sender['user_type'].toString()
                        : 'Not specified',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1),
                  ),
                  _buildGuestInfoRow(
                    Icons.business_outlined,
                    'Organization',
                    (sender['organization'] ?? '').toString().isNotEmpty
                        ? sender['organization'].toString()
                        : 'Not specified',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1),
                  ),
                  _buildGuestInfoRow(
                    Icons.shield_outlined,
                    'Verification',
                    sender['kyc_status'] == 'verified'
                        ? 'KYC & ID Verified'
                        : 'Phone Verified Only',
                  ),
                  if ((sender['bio'] ?? '').toString().isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.format_quote_rounded, size: 20, color: Colors.grey[500]),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'About',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.grey[500],
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                sender['bio'].toString(),
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  color: const Color(0xFF334155),
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Primary Direct Chat Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => chat_page.ChatScreen(
                        ownerId: (sender['id'] ?? '').toString(),
                        name: (sender['full_name'] ?? 'Guest').toString(),
                        avatar: (sender['avatar_url'] ?? '').toString(),
                        online: true,
                      ),
                    ),
                  );
                },
                icon: SvgPicture.asset(
                  'assets/icons/Message neww.svg',
                  width: 18,
                  height: 18,
                  colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                ),
                label: Text(
                  'Message Guest',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366), // WhatsApp Green
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(50),
                  ),
                ),
                child: Text(
                  'Close',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF94A3B8)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuestTag(
    IconData icon,
    String label,
    Color textColor,
    Color bgColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: textColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  String _cleanTitle(String input, {String? type, String? message}) {
    final msg = (message ?? '').toLowerCase();
    final t = (type ?? '').toLowerCase();

    if (t == 'booking_request' || (input.toLowerCase().contains('booking') && !input.toLowerCase().contains('visit'))) {
      return 'New Booking Request';
    }
    if (t == 'visit_request' || msg.contains('visit') || input.toLowerCase().contains('visit')) {
      return 'New Visit Request';
    }
    if (t == 'payment_received' || t == 'payment' || msg.contains('payment') || input.toLowerCase().contains('payment')) {
      return 'Payment Received';
    }
    if (input.trim() == 'Khozna app' || input.trim() == 'Khozna App' || input.isEmpty) {
      return t == 'booking_request' ? 'New Booking Request' : 'New Visit Request';
    }

    String cleaned = input
        .replaceAll(RegExp(r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]', unicode: true), '')
        .replaceAll('नयाँ भुक्तानी प्राप्त', 'Payment Received')
        .replaceAll('(New Payment Received!)', '')
        .replaceAll('New Payment Received!', 'Payment Received')
        .replaceAll('New Property Visit', 'New Visit Request')
        .replaceAll('Property Visit Request', 'New Visit Request')
        .replaceAll('Booking Request Sent', 'New Booking Request')
        .replaceAll('Visit Approved!', 'Visit Request Accepted')
        .replaceAll('Booking Confirmed!', 'Booking Confirmed')
        .replaceAll(RegExp(r'[\u0900-\u097F]+'), '')
        .trim();

    return cleaned.isEmpty
        ? (t == 'booking_request' ? 'New Booking Request' : 'New Visit Request')
        : cleaned;
  }

  String _cleanMessage(String input) {
    if (input.isEmpty) return 'Guest requested a property visit.';

    String cleaned = input;

    // Pattern 1: Payment received with optional property title
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'Khozna app\s*ले\s*तपाईँको\s*कोठा\s*(\([^)]+\))?\s*को\s*लागि\s*भुक्तानी\s*पठाउनुभएको\s*छ।?', caseSensitive: false),
      (m) => 'Guest sent payment for your property ${m.group(1) ?? ""}.',
    );

    // Pattern 2: Visit request with optional property title
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'Khozna app\s*ले\s*तपाईँको\s*कोठा\s*(\([^)]+\))?\s*सीधा\s*बुक\s*गर्न\s*अनुरोध\s*गर्नुभएको\s*छ।?', caseSensitive: false),
      (m) => 'Guest requested a visit for your property ${m.group(1) ?? ""}.',
    );

    // Individual phrase fallback replacements
    cleaned = cleaned
        .replaceAll(RegExp(r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]', unicode: true), '')
        .replaceAll(RegExp(r'Khozna app\s*(ले)?', caseSensitive: false), 'Guest ')
        .replaceAll(RegExp(r'Khozna\s*app', caseSensitive: false), 'Guest')
        .replaceAll('तपाईँको कोठा', 'your property')
        .replaceAll('को लागि भुक्तानी पठाउनुभएको छ।', 'sent payment for your property.')
        .replaceAll('सीधा बुक गर्न अनुरोध गर्नुभएको छ।', 'requested a visit for your property.')
        .replaceAll('अनुरोध गर्नुभएको छ।', 'requested a visit.')
        .replaceAll('भुक्तानी पेस भयो', 'Payment proof submitted.')
        .replaceAll(RegExp(r'Hello[!.,]?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'Hi[!.,]?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'I would like to\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r"I'd like to\s*", caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+', caseSensitive: false), ' ')
        .trim();

    // HARD STRIP ANY REMAINING DEVANAGARI CHARACTERS
    cleaned = cleaned.replaceAll(RegExp(r'[\u0900-\u097F]+'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

    if (cleaned.isEmpty ||
        cleaned.toLowerCase() == 'guest' ||
        cleaned.toLowerCase() == 'requested a room visit.') {
      return 'Guest requested a property visit.';
    }

    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }

  void _showPayoutSetupModal(
    BuildContext parentContext,
    String currentEsewa,
    String currentKhalti,
    String currentAccount,
  ) {
    final esewaCtrl = TextEditingController(text: currentEsewa);
    final khaltiCtrl = TextEditingController(text: currentKhalti);
    final bankCtrl = TextEditingController(text: currentAccount);
    bool isSaving = false;

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEFF6FF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Color(0xFF1D4ED8),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Owner Payout Setup',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Receive guest payments directly',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.pop(modalCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '💰 When guests pay for your property, funds are held securely in Khozna Escrow. Upon guest check-in, Khozna dispatches 100% of your earnings directly to your registered eSewa, Khalti, or Bank Account.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF475569),
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'eSewa Mobile Number',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: esewaCtrl,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.inter(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'e.g. 9801234567',
                    prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Khalti ID / Number',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: khaltiCtrl,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.inter(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'e.g. 9801234567',
                    prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Bank Account (Bank Name & Account #)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: bankCtrl,
                  style: GoogleFonts.inter(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'e.g. NIC Asia Bank - 1234567890',
                    prefixIcon: const Icon(Icons.account_balance_rounded, size: 18),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            setModalState(() => isSaving = true);
                            final user = Supabase.instance.client.auth.currentUser;
                            if (user != null) {
                              try {
                                await Supabase.instance.client.from('profiles').update({
                                  'esewa_number': esewaCtrl.text.trim(),
                                  'khalti_number': khaltiCtrl.text.trim(),
                                  'account_holder_name': bankCtrl.text.trim(),
                                }).eq('id', user.id);

                                if (parentContext.mounted) {
                                  ScaffoldMessenger.of(parentContext).showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Payout details saved successfully!',
                                            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                      backgroundColor: const Color(0xFF059669),
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  );
                                }
                              } catch (e) {
                                debugPrint('Error saving payout account: $e');
                              }
                            }
                            if (modalCtx.mounted) Navigator.pop(modalCtx);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            'Save Payout Account',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).then((_) {
      esewaCtrl.dispose();
      khaltiCtrl.dispose();
      bankCtrl.dispose();
    });
  }
}
