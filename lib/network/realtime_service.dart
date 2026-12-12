import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RealtimeService {
  RealtimeService({
    SupabaseClient? supabase,
    ValueNotifier<bool>? connectionStatus,
  }) : _supabase = supabase ?? Supabase.instance.client,
       _connectionStatus = connectionStatus ?? ValueNotifier<bool>(false);

  final SupabaseClient _supabase;
  final ValueNotifier<bool> _connectionStatus;
  RealtimeChannel? _channel;

  ValueListenable<bool> get connectionStatus => _connectionStatus;

  Future<void> listenToRequestsAndResponses({
    required String accessToken,
    required String pharmacyId,
    required void Function(Map<String, dynamic>) onNewRequest,
    required void Function(Map<String, dynamic>) onRequestUpdated,
    required void Function(Map<String, dynamic>) onNewResponse,
    required void Function(Map<String, dynamic>) onResponseUpdated,
  }) async {
    // Remove previous subscription.
    await stopListening();

    try {
      // Authenticate the Realtime connection.
      await _supabase.realtime.setAuth(accessToken);

      debugPrint('Realtime JWT configured.');

      _channel = _supabase
          .channel('pharmacy_$pharmacyId')
          // New requests
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'request',
            callback: (payload) {
              onNewRequest(payload.newRecord);
            },
          )
          // Updated requests
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'request',
            callback: (payload) {
              onRequestUpdated(payload.newRecord);
            },
          )
          // New responses
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'response',
            callback: (payload) {
              onNewResponse(payload.newRecord);
            },
          )
          // Updated responses
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'response',
            callback: (payload) {
              onResponseUpdated(payload.newRecord);
            },
          )
          .subscribe((status, error) {
            debugPrint('Realtime status: $status');
            _connectionStatus.value =
                status == RealtimeSubscribeStatus.subscribed;

            if (error != null) {
              debugPrint('Realtime error: $error');
            }
          });
    } catch (e) {
      debugPrint('Realtime initialization failed: $e');
      rethrow;
    }
  }

  Future<void> stopListening() async {
    final channel = _channel;

    if (channel == null) return;

    _channel = null;
    _connectionStatus.value = false;

    await _supabase.removeChannel(channel);
  }
}
