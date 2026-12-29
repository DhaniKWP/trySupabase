import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tryfirebase/api/api_service.dart';
import 'package:tryfirebase/widgets/fcm_token_card.dart';
import 'package:tryfirebase/models/user_profile.dart';
import 'package:tryfirebase/services/notification_service.dart';
import 'package:tryfirebase/screens/inbox_screen.dart';
import 'package:tryfirebase/screens/profile_screen.dart';
import 'package:tryfirebase/models/activity.dart';
import 'package:tryfirebase/models/app_notification.dart';
import 'package:tryfirebase/models/chat.dart';
import 'package:tryfirebase/screens/notification_detail_screen.dart';
import 'package:tryfirebase/screens/chat_list_screen.dart';
import 'package:tryfirebase/screens/chat_room_screen.dart';
import 'package:tryfirebase/screens/contacts_screen.dart';
import 'package:tryfirebase/widgets/chat_widgets.dart';
import 'package:tryfirebase/widgets/dashboard_widgets.dart';
import 'package:tryfirebase/models/run.dart';
import 'package:tryfirebase/screens/run_history_screen.dart';
import 'package:tryfirebase/screens/run_screen.dart';


/// Dashboard setelah login (pengganti UserInfoScreen di materi 7).
///
/// Saat dibuka:
///   1. POST /api/me/login     → user tercatat di MySQL, profil diambil
///   2. POST /api/me/devices   → FCM token HP ini didaftarkan ke backend
///   3. GET  /api/me/notifications?unread=1 → jumlah belum dibaca (badge)
///   4. GET  /api/me/chats → daftar chat + jumlah pesan belum dibaca ([Materi 10])
///   5. GET  /api/me/runs?limit=1 → total jarak lari untuk kartu Lari ([Materi 12])
class DashboardScreen extends StatefulWidget {
  final User user;

  const DashboardScreen({super.key, required this.user});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<UserProfile> _profileFuture;
  NotificationPage? _notifs; // notifikasi terbaru + unreadCount
  ChatList? _chats; // [Materi 10] daftar chat + totalUnread
  RunTotals? _runTotals; // [Materi 12] total lari untuk kartu Lari
  StreamSubscription? _messageSub;
  Timer? _refreshTimer;

  int get _unread => _notifs?.unreadCount ?? 0;
  int get _chatUnread => _chats?.totalUnread ?? 0;

  @override
  void initState() {
    super.initState();
    _profileFuture = _syncWithBackend();
    // Ada notifikasi masuk saat aplikasi dibuka → perbarui badge
    _messageSub = NotificationService.onForegroundMessage.listen((_) => _loadUnread());
    // [Materi 10] Segarkan ringkasan setiap 30 detik
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadUnread());
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<UserProfile> _syncWithBackend() async {
    final profile = await ApiService.login();

    // Daftarkan device. Jika gagal, profil tetap ditampilkan.
    try {
      final token = await NotificationService.getToken();
      if (token != null) await ApiService.registerDevice(token);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal mendaftarkan device: $e');
    }

    _loadUnread();
    return profile;
  }

  /// Muat notifikasi & chat (untuk badge, statistik, dan aktivitas terbaru).
  Future<void> _loadUnread() async {
    try {
      final page = await ApiService.getNotifications();
      if (mounted) setState(() => _notifs = page);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat notifikasi: $e');
    }
    // [Materi 10] badge chat
    try {
      final chats = await ApiService.getChats();
      if (mounted) setState(() => _chats = chats);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat jumlah chat belum dibaca: $e');
    }
    // [Materi 12] total lari (cukup 1 lari, yang dibutuhkan hanya summary)
    try {
      final runs = await ApiService.getRuns(limit: 1);
      if (mounted) setState(() => _runTotals = runs.totals);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat ringkasan lari: $e');
    }
  }

  void _retry() => setState(() => _profileFuture = _syncWithBackend());

  Future<void> _logout() async {
    // Hapus token dari backend agar HP ini tidak menerima notifikasi user ini lagi
    try {
      final token = await NotificationService.getToken();
      if (token != null) await ApiService.unregisterDevice(token);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal menghapus device: $e');
    }
    await FirebaseAuth.instance.signOut();
  }

  /// Buka halaman lain, lalu muat ulang ringkasan saat kembali.
  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _loadUnread();
  }

  Future<void> _openProfile(UserProfile profile) async {
    final updated = await Navigator.push<UserProfile>(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(profile: profile)),
    );
    if (updated != null) {
      setState(() => _profileFuture = Future.value(updated));
    }
  }

  Future<void> _openInbox() => _go(const InboxScreen());

  /// [Materi 10]
  Future<void> _openChats() => _go(const ChatListScreen());
  /// [Materi 12]
  Future<void> _openRun() => _go(const RunScreen());
  Future<void> _openRunHistory() => _go(const RunHistoryScreen());

  Future<void> _openActivity(RecentActivity a) {
    if (a.kind == ActivityKind.chat) {
      final c = a.chat!;
      return _go(ChatRoomScreen(chatId: c.id, title: c.title, avatarSeed: c.peer?.id ?? c.id));
    }
    return _go(NotificationDetailScreen(data: a.notification!.toDetailMap()));
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllAsRead();
      await _loadUnread();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua notifikasi ditandai sudah dibaca')));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  /// Menu (i): info akun, FCM token (untuk uji Postman), dan Logout
  void _showInfo(UserProfile? p) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(p?.displayName ?? widget.user.email ?? '-'),
                subtitle: Text('${widget.user.email ?? ''}  •  ${p?.role ?? '-'}'),
              ),
              const ExpansionTile(
                leading: Icon(Icons.vpn_key_outlined),
                title: Text('Info teknis: FCM Token'),
                children: [FcmTokenCard()],
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('Logout', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Dashboard'),
            actions: [
              // [Materi 10] tombol chat + jumlah pesan belum dibaca
              IconButton(
                tooltip: 'Chat',
                onPressed: _openChats,
                icon: Badge(
                  isLabelVisible: _chatUnread > 0,
                  backgroundColor: ChatColors.accent,
                  label: Text('$_chatUnread'),
                  child: const Icon(Icons.chat),
                ),
              ),
              IconButton(
                tooltip: 'Info & Logout',
                onPressed: () => _showInfo(profile),
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
          body: _buildBody(snapshot),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<UserProfile> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              Text(snapshot.error.toString(), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _retry, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    final p = snapshot.data!;
    final activities = RecentActivity.merge(
      chats: _chats?.items ?? const [],
      notifications: _notifs?.items ?? const [],
    );

    return RefreshIndicator(
      onRefresh: _loadUnread,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _header(p),
          const SizedBox(height: 16),
          // [Materi 10] kartu Chat
          DashboardCard(
            onTap: _openChats,
            child: Row(
              children: [
                const IconBubble(icon: Icons.chat),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Chat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(
                        _chatUnread > 0 ? '$_chatUnread pesan belum dibaca' : 'Kirim pesan ke teman & dosen',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.black45),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // [Materi 12] kartu Lari: buka pelacak, atau langsung ke Riwayat
          DashboardCard(
            onTap: _openRun,
            child: Row(
              children: [
                IconBubble(icon: Icons.directions_run, color: Colors.deepOrange.shade700),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Lari', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(
                        (_runTotals?.totalRuns ?? 0) > 0
                            ? 'Total ${formatJarak(_runTotals!.totalDistanceM)} km • ${_runTotals!.totalRuns} lari'
                            : 'Lacak jarak, waktu & pace lari Anda',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: _openRunHistory, child: const Text('Riwayat')),
              ],
            ),
          ),

          const SectionTitle('Statistik'),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.bar_chart,
                  value: '$_chatUnread',
                  label: 'Pesan belum dibaca',
                  caption: '${_chats?.items.length ?? 0} percakapan',
                  onTap: _openChats,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  icon: Icons.insights,
                  color: Colors.orange.shade800,
                  value: '$_unread',
                  label: 'Notifikasi baru',
                  caption: '${_notifs?.items.length ?? 0} notifikasi terakhir',
                  onTap: _openInbox,
                ),
              ),
            ],
          ),

          const SectionTitle('Aktivitas Terbaru'),
          DashboardCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: activities.isEmpty
                ? const ListTile(
              leading: Icon(Icons.schedule),
              title: Text('Belum ada aktivitas'),
              subtitle: Text('Pesan & notifikasi terbaru akan muncul di sini'),
            )
                : Column(
              children: [
                for (final a in activities)
                  ActivityTile(activity: a, onTap: () => _openActivity(a)),
              ],
            ),
          ),

          const SectionTitle('Aksi Cepat'),
          Row(
            children: [
              Expanded(
                child: QuickAction(icon: Icons.edit_note, label: 'Ubah\nProfil', onTap: () => _openProfile(p)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(icon: Icons.inbox_outlined, label: 'Kotak\nMasuk', onTap: _openInbox),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(
                    icon: Icons.add_comment_outlined, label: 'Chat\nBaru', onTap: () => _go(const ContactsScreen())),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(icon: Icons.done_all, label: 'Tandai\nDibaca', onTap: _markAllRead),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Sapaan: foto/inisial, "Halo, Nama", dan NIM • prodi
  Widget _header(UserProfile p) {
    final photo = p.photoUrl ?? widget.user.photoURL;
    final firstName = p.displayName.split(' ').first;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openProfile(p),
      child: Row(
        children: [
          photo != null
              ? CircleAvatar(radius: 30, backgroundImage: NetworkImage(photo))
              : ChatAvatar(name: p.displayName, seed: p.id, radius: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Halo, $firstName', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  p.isComplete ? '${p.nim} • ${p.prodi}' : 'Lengkapi profil Anda (NIM & prodi) →',
                  style: TextStyle(color: p.isComplete ? Colors.black54 : Colors.orange.shade800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
