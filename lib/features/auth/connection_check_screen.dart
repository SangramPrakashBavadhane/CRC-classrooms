import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../models/room.dart';
import '../../services/room_services.dart';

/// Temporary DB + table verification screen (replaced in Part 3).
class ConnectionCheckScreen extends StatefulWidget {
  const ConnectionCheckScreen({super.key, this.initError});

  final String? initError;

  @override
  State<ConnectionCheckScreen> createState() => _ConnectionCheckScreenState();
}

class _ConnectionCheckScreenState extends State<ConnectionCheckScreen> {
  String _status = 'Loading rooms from Supabase...';
  bool? _isConnected;
  List<Room> _rooms = [];

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (widget.initError != null) {
      setState(() {
        _isConnected = false;
        _status = widget.initError!;
      });
      return;
    }

    try {
      final rooms = await RoomService().fetchAllRooms();
      setState(() {
        _isConnected = true;
        _rooms = rooms;
        _status = 'Connected! Loaded ${rooms.length} CRC rooms from Supabase.';
      });
    } catch (e) {
      setState(() {
        _isConnected = false;
        _status = 'DB read error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(dotenv.env['SUPABASE_URL'] ?? '')?.host ?? '-';

    return Scaffold(
      appBar: AppBar(title: const Text('CRC Smart Classroom — Part 2C Check')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (_isConnected == null)
              const CircularProgressIndicator()
            else
              Icon(
                _isConnected! ? Icons.check_circle : Icons.error,
                color: _isConnected! ? Colors.green : Colors.red,
                size: 56,
              ),
            const SizedBox(height: 12),
            Text(_status, textAlign: TextAlign.center),
            Text('Host: $host', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: _rooms.length,
                itemBuilder: (context, index) {
                  final r = _rooms[index];
                  return ListTile(
                    dense: true,
                    title: Text('${r.building} Room ${r.roomCode}'),
                    subtitle:
                        Text('Floor ${r.floorNumber} · Capacity ${r.capacity}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
