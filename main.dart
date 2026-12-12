import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const WalakApp());

const bg = Color(0xFF0F0B1E);
const surface = Color(0xFF1C1636);
const purple = Color(0xFF7C4DFF);
const pink = Color(0xFFFF4D8D);
const brand = LinearGradient(
  colors: [purple, pink],
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
);

class Contact {
  const Contact(this.name, this.last, this.time, this.unread, this.color, this.online);
  final String name;
  final String last;
  final String time;
  final int unread;
  final Color color;
  final bool online;
}

const contacts = [
  Contact('أحمد', 'ولك وينك؟ 😂', '4:30 م', 2, Color(0xFF26A69A), true),
  Contact('سارة', 'شفت الريل الجديد؟', '3:12 م', 1, Color(0xFFEC407A), true),
  Contact('محمد', 'تمام، بحكيك بعدين', 'أمس', 0, Color(0xFF42A5F5), false),
  Contact('ليان', '🎤 رسالة صوتية', 'أمس', 0, Color(0xFFFFA726), true),
];

class WalakApp extends StatelessWidget {
  const WalakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ولك الووو',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: purple,
        scaffoldBackgroundColor: bg,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomePage(),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.contact, {super.key, this.radius = 28});
  final Contact contact;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: contact.color,
          child: Text(
            contact.name.substring(0, 1),
            style: TextStyle(
                fontSize: radius * 0.8, color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        if (contact.online)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(
                color: Colors.greenAccent,
                shape: BoxShape.circle,
                border: Border.all(color: bg, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class Header extends StatelessWidget {
  const Header(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 22),
      decoration: const BoxDecoration(
        gradient: brand,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Text(title,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white)),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  final Map<String, List<String>> messages = {};

  @override
  Widget build(BuildContext context) {
    final pages = [ChatsPage(messages: messages), const CallsPage(), const ReelsPage()];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        backgroundColor: surface,
        indicatorColor: purple,
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'الدردشة'),
          NavigationDestination(icon: Icon(Icons.call_rounded), label: 'المكالمات'),
          NavigationDestination(icon: Icon(Icons.play_circle_fill_rounded), label: 'ريلز'),
        ],
      ),
    );
  }
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, required this.messages});
  final Map<String, List<String>> messages;

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  Future<void> open(Contact c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoom(
          contact: c,
          messages: widget.messages.putIfAbsent(c.name, () => []),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header('ولك الووو 👋'),
        SizedBox(
          height: 108,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
            children: [
              for (final c in contacts)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(gradient: brand, shape: BoxShape.circle),
                        child: Avatar(c),
                      ),
                      const SizedBox(height: 6),
                      Text(c.name),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final c in contacts)
                Card(
                  color: surface,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Avatar(c, radius: 26),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      widget.messages[c.name]?.lastOrNull ?? c.last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(c.time, style: const TextStyle(fontSize: 12, color: Colors.white54)),
                        if (c.unread > 0 && !widget.messages.containsKey(c.name)) ...[
                          const SizedBox(height: 4),
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: pink,
                            child: Text('${c.unread}',
                                style: const TextStyle(fontSize: 11, color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                    onTap: () => open(c),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.contact, required this.messages});
  final Contact contact;
  final List<String> messages;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final input = TextEditingController();

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() => widget.messages.add(text));
    input.clear();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Widget bubble(String text, bool mine) {
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          gradient: mine ? brand : null,
          color: mine ? null : surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: const TextStyle(fontSize: 16, color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: surface,
        title: Row(
          children: [
            Avatar(c, radius: 18),
            const SizedBox(width: 10),
            Text(c.name),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  bubble(c.last, false),
                  for (final m in widget.messages) bubble(m, true),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      onSubmitted: (_) => send(),
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة...',
                        filled: true,
                        fillColor: surface,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(gradient: brand, shape: BoxShape.circle),
                    child: IconButton(
                        onPressed: send,
                        icon: const Icon(Icons.send_rounded, color: Colors.white)),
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

class CallsPage extends StatelessWidget {
  const CallsPage({super.key});

  @override
  Widget build(BuildContext context) {
    void call(Contact c, bool video) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CallScreen(contact: c, video: video)),
        );
    return Column(
      children: [
        const Header('المكالمات 📞'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final c in contacts)
                Card(
                  color: surface,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Avatar(c, radius: 26),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(c.time, style: const TextStyle(color: Colors.white54)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                            onPressed: () => call(c, false),
                            icon: const Icon(Icons.call_rounded, color: Colors.greenAccent)),
                        IconButton(
                            onPressed: () => call(c, true),
                            icon: const Icon(Icons.videocam_rounded, color: pink)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.contact, required this.video});
  final Contact contact;
  final bool video;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  int seconds = 0;
  bool muted = false;
  bool speaker = false;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Widget round(IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Icon(icon, size: 30, color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final time =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF4A2C9D), bg],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 70),
              Avatar(widget.contact, radius: 70),
              const SizedBox(height: 20),
              Text(widget.contact.name,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('${widget.video ? 'فيديو' : 'صوت'} (تجريبي)  $time',
                  style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  round(muted ? Icons.mic_off : Icons.mic, muted ? purple : Colors.white24,
                      () => setState(() => muted = !muted)),
                  round(Icons.call_end, Colors.red, () => Navigator.pop(context)),
                  round(Icons.volume_up, speaker ? purple : Colors.white24,
                      () => setState(() => speaker = !speaker)),
                ],
              ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
  }
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final liked = <int>{};

  Widget action(IconData icon, String label, {Color color = Colors.white, VoidCallback? onTap}) {
    return Column(
      children: [
        IconButton(onPressed: onTap ?? () {}, iconSize: 36, icon: Icon(icon, color: color)),
        Text(label),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const looks = [
      ([Color(0xFF3F2B96), Color(0xFFA8C0FF)], '🌆', 'غروب عمّان'),
      ([Color(0xFF11998E), Color(0xFF38EF7D)], '🌿', 'طلعة الجمعة'),
      ([Color(0xFFC31432), Color(0xFF240B36)], '🍔', 'أطيب أكلة'),
      ([Color(0xFFF7971E), Color(0xFFFFD200)], '⚽', 'جول خرافي'),
    ];
    return PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: looks.length,
      itemBuilder: (_, i) {
        final (colors, emoji, caption) = looks[i];
        final c = contacts[i];
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Center(child: Text(emoji, style: const TextStyle(fontSize: 130))),
                const PositionedDirectional(
                  start: 18,
                  top: 14,
                  child: Text('ريلز', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                ),
                PositionedDirectional(
                  start: 16,
                  bottom: 20,
                  child: Row(
                    children: [
                      Avatar(c, radius: 22),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          Text(caption),
                        ],
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  end: 8,
                  bottom: 20,
                  child: Column(
                    children: [
                      action(
                        Icons.favorite,
                        liked.contains(i) ? '121' : '120',
                        color: liked.contains(i) ? Colors.red : Colors.white,
                        onTap: () =>
                            setState(() => liked.contains(i) ? liked.remove(i) : liked.add(i)),
                      ),
                      action(Icons.mode_comment, '14'),
                      action(Icons.send, 'مشاركة'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
