import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF1B5E20), useMaterial3: true),
    home: const Home(),
  ));
}

class Veg {
  final String name, emoji, unit;
  int? price;
  Veg(this.name, this.emoji, [this.unit = '૧ કિલો']);
}

const q = '૨૫૦ ગ્રામ';
List<Veg> freshList() => [
      Veg('બટાકા', '🥔'), Veg('ડુંગળી', '🧅'), Veg('ટામેટા', '🍅'),
      Veg('રીંગણ', '🍆'), Veg('ભીંડા', '🌿'), Veg('ફ્લાવર', '🥦'),
      Veg('કોબી', '🥬'), Veg('દૂધી', '🥒'), Veg('કારેલા', '🥒'),
      Veg('ગવાર', '🫛'), Veg('લીલા મરચા', '🌶️', q), Veg('આદુ', '🫚', q),
      Veg('કોથમીર', '🌿', q), Veg('લીંબુ', '🍋', q),
    ];

// Index + 1 is the value (1 to 100).
final words = ('એક બે ત્રણ ચાર પાંચ છ સાત આઠ નવ દસ '
        'અગિયાર બાર તેર ચૌદ પંદર સોળ સત્તર અઢાર ઓગણીસ વીસ '
        'એકવીસ બાવીસ ત્રેવીસ ચોવીસ પચ્ચીસ છવ્વીસ સત્તાવીસ અઠ્ઠાવીસ ઓગણત્રીસ ત્રીસ '
        'એકત્રીસ બત્રીસ તેત્રીસ ચોત્રીસ પાંત્રીસ છત્રીસ સાડત્રીસ આડત્રીસ ઓગણચાલીસ ચાલીસ '
        'એકતાલીસ બેતાલીસ તેતાલીસ ચુંમાલીસ પિસ્તાલીસ છેતાલીસ સુડતાલીસ અડતાલીસ ઓગણપચાસ પચાસ '
        'એકાવન બાવન ત્રેપન ચોપન પંચાવન છપ્પન સત્તાવન અઠ્ઠાવન ઓગણસાઠ સાઠ '
        'એકસઠ બાસઠ ત્રેસઠ ચોસઠ પાંસઠ છાસઠ સડસઠ અડસઠ અગણોસિત્તેર સિત્તેર '
        'એકોતેર બોતેર તોતેર ચુમોતેર પંચોતેર છોતેર સિત્યોતેર ઇઠ્યોતેર ઓગણાએંસી એંસી '
        'એક્યાસી બ્યાસી ત્યાસી ચોર્યાસી પંચાસી છ્યાસી સત્યાસી અઠ્યાસી નેવ્યાસી નેવું '
        'એકાણું બાણું ત્રાણું ચોરાણું પંચાણું છન્નું સત્તાણું અઠ્ઠાણું નવ્વાણું સો')
    .split(' ');

const bigWords = {
  'પચીસ': 25, 'એશી': 80, 'એકસો': 100, 'સવાસો': 125, 'દોઢસો': 150,
  'બસો': 200, 'બસ્સો': 200, 'અઢીસો': 250, 'ત્રણસો': 300, 'ચારસો': 400,
  'પાંચસો': 500, 'છસો': 600, 'સાતસો': 700, 'આઠસો': 800, 'નવસો': 900,
  'હજાર': 1000,
};

List<String> tokens(String s) =>
    s.split(RegExp(r'[\s,.!?।]+')).where((t) => t.isNotEmpty).toList();

int? parsePrice(String input) {
  var s = input.replaceAllMapped(RegExp('[૦-૯]'),
      (m) => '${m[0]!.codeUnitAt(0) - '૦'.codeUnitAt(0)}');
  // Remove the unit so "એક કિલો ના વીસ" is read as 20.
  s = s.replaceAll(RegExp(r'(એક|1)\s*(કિલો|kg)|(250|અઢીસો)\s*ગ્રામ'), ' ');
  int? value;
  final digits = RegExp(r'\d+').firstMatch(s);
  if (digits != null) {
    value = int.tryParse(digits[0]!);
  } else {
    for (final t in tokens(s)) {
      final i = words.indexOf(t);
      final n = bigWords[t] ?? (i >= 0 ? i + 1 : null);
      if (n == null) continue;
      if (value == null) {
        value = n;
      } else if (value >= 100 && n < 100) {
        value += n; // e.g. એકસો વીસ
      }
    }
  }
  return value != null && value >= 1 && value <= 1000 ? value : null;
}

bool has(String s, List<String> list) => tokens(s).any(list.contains);
const skipWords = ['નથી', 'ના', 'આગળ', 'બંધ'];
const noWords = ['ના', 'નહીં', 'નહિ', 'નથી', 'બંધ'];
const yesWords = ['હા', 'હાં', 'મોકલો', 'મોકલી', 'બરાબર'];

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  final tts = FlutterTts();
  final stt = SpeechToText();
  List<Veg> vegs = freshList();
  Completer<String>? pending;
  String heard = '', status = 'શરૂ થાય છે...';
  int run = 0, index = 0;
  bool micReady = false, listening = false, finished = false;
  String day = DateTime.now().toString().substring(0, 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }

  // A new day starts a fresh list, even if the app stayed open.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    WakelockPlus.enable();
    final today = DateTime.now().toString().substring(0, 10);
    if (today != day) {
      day = today;
      restart();
    }
  }

  Future<void> boot() async {
    await WakelockPlus.enable();
    await tts.awaitSpeakCompletion(true);
    await tts.setLanguage('gu-IN');
    await tts.setSpeechRate(0.42);
    await initMic(); // asks for microphone permission on first launch
    try {
      await scheduleReminder();
    } catch (e) {
      debugPrint('Reminder failed: $e');
    }
    restart();
  }

  Future<void> initMic() async {
    micReady = await stt.initialize(
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') finishListening();
      },
      onError: (_) => finishListening(),
    );
  }

  // Waits briefly so a late final result is not lost.
  void finishListening() {
    final c = pending;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (c != null && !c.isCompleted) c.complete(heard);
    });
  }

  Future<void> scheduleReminder() async {
    tzdata.initializeTimeZones();
    final india = tz.getLocation('Asia/Kolkata');
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    await plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    final now = tz.TZDateTime.now(india);
    var at = tz.TZDateTime(india, now.year, now.month, now.day, 10);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    Future<void> schedule(AndroidScheduleMode mode) => plugin.zonedSchedule(
          10,
          'તાજા શાકભાજીવાળા',
          '🥬 આજના શાકભાજીના ભાવ નાખો',
          at,
          const NotificationDetails(
              android: AndroidNotificationDetails('daily', 'રોજની યાદ',
                  importance: Importance.max, priority: Priority.high)),
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  Future<void> say(String text) async {
    if (!mounted) return;
    setState(() => status = text);
    await tts.speak(text);
  }

  Future<String> listen() async {
    final r = run;
    await stt.cancel();
    await Future.delayed(const Duration(milliseconds: 350));
    if (r != run || !mounted) return '';
    final c = Completer<String>();
    pending = c;
    setState(() {
      heard = '';
      listening = true;
    });
    try {
      await stt.listen(
        localeId: 'gu_IN',
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 4),
        listenOptions: SpeechListenOptions(partialResults: true),
        onResult: (res) {
          if (pending != c || c.isCompleted) return;
          setState(() => heard = res.recognizedWords);
          if (res.finalResult) c.complete(heard);
        },
      );
    } catch (_) {
      if (!c.isCompleted) c.complete('');
    }
    final text = await c.future
        .timeout(const Duration(seconds: 13), onTimeout: () => heard);
    if (mounted) setState(() => listening = false);
    return text;
  }

  // Cancels whatever is speaking or listening.
  void stop() {
    run++;
    tts.stop();
    stt.cancel();
    if (pending != null && !pending!.isCompleted) pending!.complete('');
  }

  void restart() {
    stop();
    vegs = freshList();
    flow(0, greet: true);
  }

  Future<void> flow(int start, {bool greet = false}) async {
    final r = ++run;
    bool gone() => r != run || !mounted;
    setState(() {
      finished = false;
      index = start;
    });
    if (!micReady) {
      await say('માઇક ચાલુ નથી. માઇકની પરવાનગી આપો.');
      return;
    }
    if (greet) await say('નમસ્તે! તાજા શાકભાજીવાળાના આજના ભાવ લખીએ.');
    for (var i = start; i < vegs.length; i++) {
      if (gone()) return;
      final v = vegs[i];
      setState(() => index = i);
      await say('આજે ${v.name} નો ${v.unit} નો શું ભાવ છે?');
      // First attempt plus 2 retries.
      for (var attempt = 0; attempt < 3; attempt++) {
        if (gone()) return;
        final text = await listen();
        if (gone()) return;
        final price = parsePrice(text);
        if (price != null) {
          setState(() => v.price = price);
          await say('${v.name}, $price રૂપિયા.');
          break;
        }
        if (has(text, skipWords)) {
          v.price = null;
          break;
        }
        if (attempt < 2) {
          await say(text.isEmpty
              ? 'અવાજ સંભળાયો નહીં, ફરીથી બોલો'
              : 'એક થી એક હજાર સુધીનો ભાવ ફરીથી બોલો');
        }
      }
    }
    if (!gone()) await review(r);
  }

  Future<void> review(int r) async {
    bool gone() => r != run || !mounted;
    setState(() => finished = true);
    final chosen = vegs.where((v) => v.price != null).toList();
    if (chosen.isEmpty) {
      await say('લિસ્ટમાં કોઈ ભાવ નથી.');
      return;
    }
    await say('આજનું લિસ્ટ સાંભળો.');
    for (final v in chosen) {
      if (gone()) return;
      await say('${v.name}, ${v.unit}, ${v.price} રૂપિયા.');
    }
    if (gone()) return;
    await say(
        'શું આ લિસ્ટ તાજા શાકભાજીવાળા ગ્રુપમાં મોકલી દઉં? હા કે ના બોલો.');
    for (var attempt = 0; attempt < 3; attempt++) {
      if (gone()) return;
      final text = await listen();
      if (gone()) return;
      if (has(text, noWords)) {
        await say('સારું, મોકલ્યું નથી. ભાવ બદલવા માટે તેના પર દબાવો.');
        return;
      }
      if (has(text, yesWords)) {
        await send();
        return;
      }
      if (attempt < 2) await say('હા કે ના બોલો.');
    }
    await say('મોકલવા માટે નીચેનું લીલું બટન દબાવો.');
  }

  Future<void> send() async {
    final d = DateTime.now();
    final lines = vegs
        .where((v) => v.price != null)
        .map((v) => '${v.emoji} ${v.name} (${v.unit}) - ₹${v.price}')
        .join('\n');
    if (lines.isEmpty) return;
    final msg = '🥬 *તાજા શાકભાજીવાળા* 🥬\n'
        '📅 તારીખ: ${d.day}/${d.month}/${d.year}\n\n'
        '$lines\n\n🙏 ઓર્ડર માટે મેસેજ કરો.';
    await say('વોટ્સએપ ખુલે છે. ગ્રુપ પસંદ કરીને મોકલો દબાવો.');
    var ok = false;
    try {
      ok = await launchUrl(
          Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) await say('વોટ્સએપ ખુલ્યું નહીં.');
  }

  Future<void> edit(int i) async {
    stop();
    setState(() => listening = false);
    final box = TextEditingController(text: vegs[i].price?.toString() ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${vegs[i].emoji} ${vegs[i].name} (${vegs[i].unit})'),
        content: TextField(
          controller: box,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 48),
          decoration: const InputDecoration(prefixText: '₹ '),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c, box.text),
            child: const Text('સાચવો', style: TextStyle(fontSize: 28)),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final price = value == null ? null : parsePrice(value);
    if (price != null) vegs[i].price = price;
    if (finished) {
      review(++run);
    } else {
      flow(price != null ? i + 1 : i);
    }
  }

  void skip() {
    stop();
    vegs[index].price = null;
    flow(index + 1);
  }

  Widget big(String label, Color color, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: color, minimumSize: const Size(0, 80)),
            onPressed: onTap,
            child: Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const ink = Colors.black;
    const bold = TextStyle(
        fontSize: 26, color: ink, fontWeight: FontWeight.bold);
    final v = vegs[index < vegs.length ? index : vegs.length - 1];
    return Scaffold(
      backgroundColor: const Color(0xFFFFFDE7),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        title: const Text('🥬 તાજા શાકભાજીવાળા'),
        actions: [
          IconButton(
              iconSize: 36,
              tooltip: 'ફરીથી શરૂ કરો',
              onPressed: () async {
                if (!micReady) await initMic();
                restart();
              },
              icon: const Icon(Icons.refresh)),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              if (!finished)
                Text('${v.emoji} ${v.name}',
                    style: bold.copyWith(fontSize: 40)),
              Text(status, textAlign: TextAlign.center, style: bold),
              if (listening)
                Text('🎤 બોલો... $heard',
                    style: bold.copyWith(color: const Color(0xFFB71C1C))),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: vegs.length,
              itemBuilder: (_, i) => ListTile(
                tileColor: !finished && i == index
                    ? const Color(0xFFFFE082)
                    : null,
                leading:
                    Text(vegs[i].emoji, style: const TextStyle(fontSize: 32)),
                title: Text(vegs[i].name, style: bold),
                subtitle: Text(vegs[i].unit,
                    style: const TextStyle(fontSize: 18, color: ink)),
                trailing: Text(
                    vegs[i].price == null ? '—' : '₹${vegs[i].price}',
                    style: bold.copyWith(fontSize: 30)),
                onTap: () => edit(i),
              ),
            ),
          ),
          Row(
              children: finished
                  ? [
                      big('📤 વોટ્સએપ પર મોકલો', const Color(0xFF1B5E20), () {
                        stop();
                        send();
                      })
                    ]
                  : [
                      big('⏭️ આગળ', const Color(0xFFB71C1C), skip),
                      big('✏️ ભાવ લખો', const Color(0xFF0D47A1),
                          () => edit(index)),
                    ]),
        ]),
      ),
    );
  }
}
