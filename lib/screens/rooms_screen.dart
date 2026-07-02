import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'room_detail_screen.dart';
import 'room_form_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  List<Room> _rooms = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rooms = await DBHelper.instance.getRooms();
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rooms')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RoomFormScreen()));
          _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add room'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _rooms.isEmpty
              ? const Center(
                  child: Text(
                    'No rooms yet.\nTap "Add room" to create the first one.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 88),
                  itemCount: _rooms.length,
                  itemBuilder: (context, i) {
                    final room = _rooms[i];
                    return Card(
                      child: ListTile(
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  RoomDetailScreen(roomId: room.id!)));
                          _load();
                        },
                        leading: CircleAvatar(
                          backgroundColor: AppColors.background,
                          child: Text(
                            room.roomNumber,
                            style: const TextStyle(
                                color: AppColors.gold,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                        title:
                            Text(room.isOccupied ? room.tenantName : 'Vacant'),
                        subtitle: Text(
                          'Rent ${Fmt.money(room.basicRent)}'
                          '${room.balance > 0 ? '  •  Due ${Fmt.money(room.balance)}' : ''}',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                        trailing: Icon(
                          room.isOccupied
                              ? Icons.person
                              : Icons.door_front_door_outlined,
                          color: room.isOccupied
                              ? AppColors.gold
                              : AppColors.textSecondary,
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
