import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart' as google_maps;

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin local =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
  const androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const settings = InitializationSettings(
    android: androidSettings,
  );

  await local.initialize(
    settings,
    onDidReceiveNotificationResponse: (response) {
      final bookingId = response.payload;

      if (bookingId == null || bookingId.isEmpty) return;

      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => FindingPage(bookingId: bookingId),
        ),
      );
    },
  );
}
    
  static Future<void> requestPermission() async {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  }
  
   static void listenForegroundMessages() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final notification = message.notification;

      if (notification == null) return;

      await local.show(
       message.hashCode,
       notification.title ?? 'Chakaria Taxi',
       notification.body ?? '',
       const NotificationDetails(
         android: AndroidNotificationDetails(
           'chakaria_taxi_channel',
           'Chakaria Taxi Notifications',
           channelDescription: 'Ride and app notifications',
           importance: Importance.max,
           priority: Priority.high,
         ),
       ),
      );
    });
   }
  
   static final Map<String, String> lastRideStatus = {};

   static Future<void> showRideStatus(
     String bookingId,
     String status,
   ) async {
     final previousStatus = lastRideStatus[bookingId];

     // প্রথমবারের স্ট্যাটাসে নোটিফিকেশন নয়
     if (previousStatus == null) {
       lastRideStatus[bookingId] = status;
       return;
     }

     // একই স্ট্যাটাসে বারবার নোটিফিকেশন নয়
     if (previousStatus == status) return;

     lastRideStatus[bookingId] = status;

     String title = 'Chakaria Taxi';
     String message = '';

     switch (status) {
       case 'accepted':
         title = 'ড্রাইভার বুকিং গ্রহণ করেছেন';
         message = 'আপনার ড্রাইভার রাইড গ্রহণ করেছেন।';
         break;

       case 'started':
         title = 'যাত্রা শুরু হয়েছে';
         message = 'আপনার যাত্রা শুরু হয়েছে।';
         break;

       case 'completed':
         title = 'যাত্রা সম্পন্ন হয়েছে';
         message = 'আপনার যাত্রা সম্পন্ন হয়েছে।';
         break;

       case 'cancelled':
         title = 'রাইড বাতিল হয়েছে';
         message = 'আপনার বুকিং বাতিল হয়েছে।';
         break;

       default:
         return;
     }

     await local.show(
       bookingId.hashCode ^ status.hashCode,
       title,
       message,
       const NotificationDetails(
         android: AndroidNotificationDetails(
           'chakaria_taxi_channel',
           'Chakaria Taxi Notifications',
           channelDescription: 'Ride status notifications',
           importance: Importance.max,
           priority: Priority.high,
         ),
       ),
       payload: bookingId,
    );
  }

   static Future<void> saveTokenForUser(User user) async {
    final token = await FirebaseMessaging.instance.getToken();

    if (token == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({
      'fcmToken': token,
      'tokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'fcmToken': newToken,
        'tokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  FirebaseMessaging.onBackgroundMessage(
   firebaseMessagingBackgroundHandler,
  );

  await NotificationService.initialize();
  await NotificationService.requestPermission();
  NotificationService.listenForegroundMessages();
  
  runApp(const ChakariaTaxi());
}

const green = Color(0xFF168A52);
final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();
final FirebaseFirestore db = FirebaseFirestore.instance;

class ChakariaTaxi extends StatelessWidget {
  const ChakariaTaxi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Chakaria Taxi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: green,
        scaffoldBackgroundColor: const Color(0xFFF7FAF8),
      ),
      home: const SplashPage(),
    );
  }
}

void openPage(BuildContext context, Widget page) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => page),
  );
}

Future<Widget> getPostLoginPage(User user) async {
  final doc = await db.collection('users').doc(user.uid).get();
  
  await NotificationService.saveTokenForUser(user);

  if (doc.exists) {
    return const HomePage();
  } else {
    return const RegisterPage();
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_taxi, size: 90, color: green),
            const SizedBox(height: 15),
            const Text('Chakaria Taxi',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => openPage(context, const WelcomePage()),
              child: const Text('শুরু করুন'),
            ),
          ],
        ),
      ),
    );
  }
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'স্বাগতম',
        message: 'নিরাপদ ভ্রমণ, সব সময়।',
        icon: Icons.local_taxi,
        button: 'লগইন করুন',
        next: const LoginPage(),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final phoneController = TextEditingController();
  bool loading = false;

  Future<void> sendOtp() async {
    String phone = phoneController.text.trim();

    if (phone.startsWith('0')) {
      phone = '+880${phone.substring(1)}';
    } else if (!phone.startsWith('+')) {
      phone = '+880$phone';
    }

    if (!RegExp(r'^\+8801[3-9]\d{8}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক বাংলাদেশি মোবাইল নম্বর দিন')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        
        verificationCompleted: (credential) async {
  final result =
      await FirebaseAuth.instance.signInWithCredential(credential);

  final user = result.user;
  if (user == null || !mounted) return;

  final page = await getPostLoginPage(user);

  if (!mounted) return;

  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => page),
    (route) => false,
  );
},
        
        verificationFailed: (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(error.message ?? 'OTP পাঠানো যায়নি')),
            );
          }
        },
        codeSent: (verificationId, resendToken) {
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OtpPage(
                  verificationId: verificationId,
                  phoneNumber: phone,
                ),
              ),
            );
          }
        },
        codeAutoRetrievalTimeout: (verificationId) {},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('সমস্যা হয়েছে: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ফোন লগইন')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'মোবাইল নম্বর',
                hintText: '01XXXXXXXXX',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: loading ? null : sendOtp,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('OTP পাঠান'),
            ),
          ],
        ),
      ),
    );
  }
}

class OtpPage extends StatefulWidget {
  final String verificationId;
  final String phoneNumber;

  const OtpPage({
    super.key,
    required this.verificationId,
    required this.phoneNumber,
  });

  @override State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final otpController = TextEditingController();
  bool loading = false;

  Future<void> verifyOtp() async {
    final smsCode = otpController.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(smsCode)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('৬ সংখ্যার OTP লিখুন')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: widget.verificationId,
        smsCode: smsCode,
      );

      final result =
    await FirebaseAuth.instance.signInWithCredential(credential);

final user = result.user;
if (user == null || !mounted) return;

final page = await getPostLoginPage(user);

if (!mounted) return;

Navigator.pushAndRemoveUntil(
  context,
  MaterialPageRoute(builder: (_) => page),
  (route) => false,
);
      
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message ?? 'OTP সঠিক নয়'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('সমস্যা হয়েছে: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OTP যাচাই')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text('OTP পাঠানো হয়েছে: ${widget.phoneNumber}'),
            const SizedBox(height: 18),
            TextField(
              controller: otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '৬ সংখ্যার OTP',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: loading ? null : verifyOtp,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('যাচাই করুন'),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final nameController = TextEditingController();
  bool loading = false;

  Future<void> saveUser() async {
    final user = FirebaseAuth.instance.currentUser;
    final name = nameController.text.trim();

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আগে লগইন করুন')),
      );
      return;
    }

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আপনার নাম লিখুন')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      await db.collection('users').doc(user.uid).set({
        'name': name,
        'phone': user.phoneNumber ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      openPage(context, const PermissionPage());
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('তথ্য সেভ হয়নি: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('রেজিস্ট্রেশন'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'আপনার নাম',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : saveUser,
                child: Text(
                  loading ? 'সেভ হচ্ছে...' : 'পরবর্তী',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PermissionPage extends StatelessWidget {
  const PermissionPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'লোকেশন অনুমতি',
        message: 'আপনার কাছাকাছি গাড়ি খুঁজে পেতে লোকেশন প্রয়োজন হবে।',
        icon: Icons.location_on,
        button: 'এগিয়ে যান',
        next: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final fromController = TextEditingController();
  final toController = TextEditingController();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
    rideSubscription;

  bool firstRideSnapshot = true;
  final List<String> destinationList = [
  // =========================
  // চকরিয়া পৌরসভা ও পরিচিত স্থান
  // =========================
  'চকরিয়া',
  'চকরিয়া পৌরসভা',
  'চকরিয়া বাজার',
  'চকরিয়া নতুন বাজার',
  'চকরিয়া বাস টার্মিনাল',
  'চকরিয়া হাসপাতাল',
  'চকরিয়া সরকারি কলেজ',
  'চকরিয়া রেলস্টেশন',
  'চিরিঙ্গা',
  'চিরিঙ্গা বাজার',
  'দিগর পানখালী',
  'নির্মাণখালী',
  'পুরকুকুরিয়া',
  'খোয়াজ নগর',

  // =========================
  // চকরিয়ার ইউনিয়ন
  // =========================
  'কাইয়ারবিল',
  'কাকারা',
  'কোনাখালী',
  'খুটাখালী',
  'চিরিঙ্গা ইউনিয়ন',
  'ডুলাহাজারা',
  'ঢেমুশিয়া',
  'পশ্চিম বড় ভেওলা',
  'ফাঁসিয়াখালী',
  'বড়ইতলী',
  'বদরখালী',
  'বমু বিলছড়ি',
  'ভেওলা মানিকচর',
  'সাহারবিল',
  'সুরাজপুর-মানিকপুর',
  'হারবাং',

  // =========================
  // চকরিয়ার গ্রাম ও পাড়া
  // =========================
  'মসজিদ পাড়া',
  'মুসলিম পাড়া',
  'নাথ পাড়া',
  'নোয়াপাড়া',
  'পাহাড়তলী',
  'পালপাড়া',
  'পশ্চিম বড়ুয়া পাড়া',
  'পূর্ব কিল্লার পাড়া',
  'রসাইঙ্গা পাড়া',
  'শাবাংঘাটা',
  'সিকদার পাড়া',
  'স্টেশন পাড়া',
  'উত্তর বড়ুয়া পাড়া',
  'ভিলেজার পাড়া',
  'বানিয়ারকুম',
  'বারাইন্যার চর',
  'ছোট ভেওলা',
  'চুয়ালিয়া পাড়া',
  'দিফকুল',
  'দক্ষিণ খিলছাদক',
  'হামিদুল্লাহ সিকদার পাড়া',
  'হাসিমেরকাটা',
  'ইসলামনগর',
  'খোজাখালী',
  'মাছনিয়াকাটা',
  'মাইজপাড়া',
  'খরাতি পাড়া',
  'রসুলাবাদ',
  'নাপিত পাড়া',
  'বেথুয়ারকুল',
  'ছয় নম্বর পাড়া',
  'দক্ষিণ বাহাদ্দরকাটা',
  'কোনায়ের জুমপাড়া',
  'হাজী সিকদার পাড়া',
  'কৃষ্ণপুর',
  'খঞ্জনির ঘোনা',
  'মবিন পাড়া',
  'পাহাড়িয়া পাড়া',
  'পুছলা পাড়া',
  'উত্তর বাহাদ্দরকাটা',
  'বিবিরখিল',
  'বানিয়াছড়া',
  'দেবতলী',
  'দক্ষিণ বড়ইতলী',
  'দিংগাকাটা',
  'ফতেহ আলী সিকদার পাড়া',
  'গোবিন্দপুর',
  'হাফালিয়াকাটা',
  'হিন্দু পাড়া',
  'কাটাখালী',
  'কৃষ্ণকাটা',
  'মাহমুদনগর',
  'বমুখোলা',
  'ফাদুখোলা',
  'নন্দীর বিল',
  'পাইনাশা বিল',
  'পশ্চিম পাড়া',
  'পূর্ব পাড়া',
  'পুকুরিয়াখালী',

  // =========================
  // পেকুয়া পৌরসভা ও পরিচিত স্থান
  // =========================
  'পেকুয়া',
  'পেকুয়া পৌরসভা',
  'পেকুয়া সদর',
  'পেকুয়া বাজার',
  'পেকুয়া নতুন বাজার',
  'পেকুয়া হাসপাতাল',
  'মগনামা ঘাট',

  // =========================
  // পেকুয়ার ইউনিয়ন
  // =========================
  'রাজাখালী',
  'টৈটং',
  'বারবাকিয়া',
  'মগনামা',
  'উজানটিয়া',
  'শিলখালী',

  // =========================
  // পেকুয়ার গ্রাম ও পাড়া
  // =========================
  'গোঁয়াখালী',
  'গোঁয়াখালী বটতলী পাড়া',
  'গোঁয়াখালী মাতবর পাড়া',
  'বকসু টৌকিদার পাড়া',
  'মিঠা বেপারী পাড়া',
  'সিরাদিয়া',
  'হরিণা পাড়া',
  'জালিয়াখালী',
  'মুরার পাড়া',
  'নন্দীর পাড়া',
  'মাইদিয়া',
  'মাতবর পাড়া',
  'মিয়াপাড়া',
  'পূর্ব মেহেরনামা',
  'পশ্চিম বামাখালী',
  'পূর্ব বামাখালী',
  'পূর্ব গোঁয়াখালী',
  'সাবেকগুন্ডি',
  'সরকারি ঘোনা',
  'সাখের খিলঘোনা',
  'উত্তর মেহেরনামা',
  'সিকদার পাড়া',
  'টেকপাড়া',
  'আমিলা পাড়া',
  'বকশীঘোনা',
  'বামুলা পাড়া',
  'দাশেরঘোনা',
  'দিলজান পাড়া',
  'হাজীর পাড়া',
  'কাঞ্চন পাড়া',
  'লালজান পাড়া',
  'মাঝির পাড়া',
  'মৌলভী পাড়া',
  'নয়া পাড়া',
  'পালাকাটা',
  'রব্বত আলী পাড়া',
  'রায় বাপের পাড়া',
  'সুন্দরী পাড়া',
  'ঠেকঘোনা',
  'হেদায়েতাবাদ',
  'কাচারিমোড়া',
  'মুন্সিমোড়া',
  'মাজারঘোনা',
  'পূর্ব বারবাখালী',
  'পূর্ব কাচারী পাড়া',
  'সাগুন বাগিচা',
  'সবুজ পাড়া',
  'সৈয়দনগর',
  'কোদাইল্লাদিয়া',
  'মাগঘোনা',
  'মরিচাদিয়া',
  'মটকাভাঙ্গা',
  'মুহুরী পাড়া',
  'নাপিতাদিয়া',
  'পশ্চিমকুল',
  'পুরান বহদার পাড়া',
  'পূর্বকুল রাঙ্গিখালী',
  'রাইতের পাড়া',
  'সাতঘর পাড়া',
  'শরৎঘোনা',
  'সুরদাখালী',
  'উত্তর নতুনঘোনা',
  'আনোয়ার আলী মাতবর পাড়া',
  'আলকদিয়া',
  'আন্ধারকালী',
  'বি. চৌকিদার পাড়া',
  'বালির পাড়া',
  'বাংলা পাড়া',
  'বাজার পাড়া',
  'বটতলী পাড়া',
  'ছড়িয়াভাঙ্গা',
  'বোয়ালিয়াঘোনা',
  'হিরাবনিয়া পাড়া',

  // =========================
  // বাজার ও অন্যান্য পরিচিত জায়গা
  // =========================
  'বারবাকিয়া বাজার',
  'টৈটং বাজার',
  'রাজাখালী বাজার',
  'মগনামা বাজার',
  'উজানটিয়া বাজার',
  'শিলখালী বাজার',
  'বদরখালী বাজার',
  'হারবাং বাজার',
  'খুটাখালী বাজার',
  'ফাঁসিয়াখালী বাজার',
  'ডুলাহাজারা বঙ্গবন্ধু সাফারি পার্ক',
  'মালুমঘাট',
  'মগবাজার',
  'বাঁশঘাটা বাজার',
  'শিকলঘাটা বাজার',

   // হাসপাতাল ও স্বাস্থ্যকেন্দ্র
    'চকরিয়া উপজেলা স্বাস্থ্য কমপ্লেক্স',
    'চকরিয়া সরকারি হাসপাতাল',
    'চকরিয়া ১০০ শয্যা হাসপাতাল',
    'চকরিয়া জেনারেল হাসপাতাল',
    'চকরিয়া ট্রমা সেন্টার',
    'মেমোরিয়াল খ্রিস্টান হাসপাতাল',
    'মালুমঘাট হাসপাতাল',
    'জমজম হাসপাতাল',
    'মা শিশু ও জেনারেল হাসপাতাল',
    'ম্যাক্স হাসপাতাল',
    'এশিয়ান হাসপাতাল',
    'ইউনিক হাসপাতাল',
    'সেন্ট্রাল কেয়ার হাসপাতাল',
    'চকরিয়া সিটি হাসপাতাল',
    'আহমদ হাসান মেমোরিয়াল হাসপাতাল',
    'আছিয়া মেমোরিয়াল হাসপাতাল',
    'চকরিয়া মেডিকেল সেন্টার',
    'এ কে এস ডায়াগনস্টিক সেন্টার',
    'সূর্যের হাসি ক্লিনিক',
    'পেকুয়া উপজেলা স্বাস্থ্য কমপ্লেক্স',
    'পেকুয়া হাসপাতাল',

    // চকরিয়ার স্কুল ও কলেজ
    'চকরিয়া সরকারি প্রাথমিক বিদ্যালয়',
    'চকরিয়া সরকারি উচ্চ বিদ্যালয়',
    'চকরিয়া কোরক বিদ্যাপীঠ',
    'চকরিয়া সিটি কলেজ',
    'চকরিয়া ক্যামব্রিয়ান স্কুল',
    'আল হেরা ক্যাডেট একাডেমি',
    'চকরিয়া গ্রামার স্কুল',
    'হারবাং উচ্চ বিদ্যালয়',
    'মাইজপাড়া সরকারি প্রাথমিক বিদ্যালয়',
    'মালুমঘাট খ্রিস্টান স্কুল',
    'মালুমঘাট আইডিয়াল স্কুল',
    'মেমোরিয়াল খ্রিস্টান প্রাথমিক বিদ্যালয়',
    'বদরখালী কলেজ',
    'ডুলাহাজারা ডিগ্রি কলেজ',

    // পেকুয়ার স্কুল ও কলেজ
    'পেকুয়া সরকারি মডেল জি এম সি ইনস্টিটিউশন',
    'পেকুয়া বালিকা উচ্চ বিদ্যালয়',
    'পেকুয়া মডেল স্কুল',
    'মেহেরনামা উচ্চ বিদ্যালয়',
    'মগনামা উচ্চ বিদ্যালয়',
    'রাজাখালী ফয়জুন্নেছা উচ্চ বিদ্যালয়',
    'রাজাখালী ইয়ার আলী খান আদর্শ উচ্চ বিদ্যালয়',
    'শিলখালী উচ্চ বিদ্যালয়',
    'টইটং উচ্চ বিদ্যালয়',
    'বারবাকিয়া মডেল উচ্চ বিদ্যালয়',
    'হোসনে আরা বালিকা উচ্চ বিদ্যালয়',
    'পূর্ব উজানটিয়া উচ্চ বিদ্যালয়',
    'উজানটিয়া খান বাহাদুর জুনিয়র স্কুল',
    'বারবাকিয়া ফাঁসিয়াখালী সরকারি প্রাথমিক বিদ্যালয়',

    // সাধারণ অনুসন্ধানের নাম
    'সরকারি হাসপাতাল',
    'বেসরকারি হাসপাতাল',
    'প্রাইভেট হাসপাতাল',
    'ক্লিনিক',
    'ডায়াগনস্টিক সেন্টার',
    'সরকারি প্রাথমিক বিদ্যালয়',
    'বেসরকারি প্রাথমিক বিদ্যালয়',
    'প্রাইমারি স্কুল',
    'সরকারি হাই স্কুল',
    'বেসরকারি হাই স্কুল',
    'উচ্চ বিদ্যালয়',
    'কলেজ',
    
  // ১ নং ওয়ার্ড
  'কাজীর পাড়া',
  'বাজার পাড়া',
  'আবদুল বারী পাড়া',
  'আমান পাড়া',
  'নুর বাপের পাড়া',
  'ছাবেত পাড়া',
  'তরছ পাড়া',
  'জালিয়া পাড়া',

  // ২ নং ওয়ার্ড
  'হালকাকারা',
  'লক্ষ্যারচর চরপাড়া',

  // ৩ নং ওয়ার্ড
  'লক্ষ্যারচর',
  'বাটাখালী',

  // ৪ নং ওয়ার্ড
  'নিজ পানখালী',

  // ৫ নং ওয়ার্ড
  'করাইয়াঘোনা',
  'পশ্চিম করাইয়াঘোনা',
  'দক্ষিণ করাইয়াঘোনা',
  'খন্ডকার পাড়া',
  'রশিদারবিল পাড়া',

  // ৬ নং ওয়ার্ড
  'কাহারিয়াঘোনা',
  'মধ্য চকরিয়া',

  // ৭ নং ওয়ার্ড
  'পালাকাটা',

  // ৮ নং ওয়ার্ড
  'চকরিয়া',
  'খোয়াজনগর',

  // ৯ নং ওয়ার্ড
  'পশ্চিম দিগরপানখালী',

  // বাজার ও মার্কেট
  'চকরিয়া বাজার',
  'নিউ মার্কেট',

  // পাড়া ও আবাসিক এলাকা
  'সবুজবাগ আবাসিক এলাকা',
  'হাসপাতাল পাড়া',
  'পশ্চিম হাসপাতাল পাড়া',

  // রাস্তা ও মোড়
  'হাসপাতাল রোড',
  'হালকাকারা মসজিদ মোড়',
  'বাইতুশ শরফ রোড',
  'চকরিয়া মেইন রোড',

  // অন্যান্য
  'পৌর বাস টার্মিনাল',

  // মার্কেট ও শপিং কমপ্লেক্স
  'চকরিয়া নিউ মার্কেট',
  'হাসেম মার্কেট',
  'সমিতি মার্কেট',
  'সুপার মার্কেট',
  'আনোয়ার শপিং কমপ্লেক্স',
  'জনতা শপিং কমপ্লেক্স',
  'নিউ জনতা শপিং সেন্টার',
  'এম রহমান কমপ্লেক্স',
  'হাজেরা শপিং কমপ্লেক্স',
  'চকরিয়া সিটি সেন্টার',
  'চকরিয়া কাঁচাবাজার',
  'কাজী প্লাজা',
  'সিস্টেম চকরিয়া কমপ্লেক্স',
  'হোসেন মার্কেট',
  'চকরিয়া নিউ সুপার মার্কেট',

  // দোকান ও প্রতিষ্ঠান
  'এক্সচেঞ্জ স্টোর',
  'রহিম স্টোর',
  'আদনান কম্পিউটার',
  'আল আমিন স্টোর',
  'সততা বেডিং স্টোর',
  'মা পোল্ট্রি ও ফিশ ফিড সেন্টার',
  'মিনহাজ পান বিতান',
  'আরটি মোবাইল সার্ভিসিং সেন্টার',
  'সাজিব জুয়েলার্স',
  'বৈশাখী মিষ্টি ভাণ্ডার',
  'আলম গ্লাস হাউস',
  'জাহাঙ্গীর স্টোর',
  'মেসার্স আবু সৈয়দ স্টোর',
  'জসিম স্টোর',
  'গ্যালারি অ্যাপেক্স',

  // রাস্তা ও দোকানপাটের এলাকা
  'চিরিঙ্গা স্টেশন',
  'জনতা মার্কেট রোড',
  'জনতা শপিং কমপ্লেক্স মোড়',
  'নিউ মার্কেট রোড',
  'সোসাইটি কাঁচাবাজার রোড',
  'সরকারি হাসপাতাল সড়ক',
  'ওয়াপদা সড়ক',
  'গার্লস হাইস্কুল সড়ক',
  'পুরাতন এস আলম কাউন্টার',
  'পৌর বাস টার্মিনাল সড়ক',
  'থানার রাস্তার মাথা',
  'সোসাইটি জামে মসজিদ',
];

  bool showDestinationSuggestions = false;
  bool showPickupSuggestions = false;

  List<String> get filteredDestinations {
    final query = toController.text.trim().toLowerCase();

    if (query.isEmpty) return [];

    return destinationList
        .where((place) => place.toLowerCase().contains(query))
        .take(8)
        .toList();
  }
  
  List<String> get filteredPickups {
  final query = fromController.text.trim().toLowerCase();

  if (query.isEmpty) return [];

  return destinationList
      .where((place) => place.toLowerCase().contains(query))
      .take(8)
      .toList();
}
  
   Widget buildLocationField({
  required TextEditingController controller,
  required String label,
  required String hint,
  required bool showSuggestions,
  required List<String> suggestions,
  required ValueChanged<bool> onSuggestionVisibilityChanged,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: controller,
        onChanged: (value) {
          onSuggestionVisibilityChanged(
            value.trim().isNotEmpty,
          );
        },
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: const Icon(Icons.location_on),
          border: const OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      if (showSuggestions && suggestions.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: suggestions.map((place) {
              return ListTile(
                dense: true,
                leading: const Icon(
                  Icons.location_on,
                  color: green,
                ),
                title: Text(place),
                onTap: () {
                  setState(() {
                    controller.text = place;
                    controller.selection =
                        TextSelection.collapsed(
                      offset: controller.text.length,
                    );
                    onSuggestionVisibilityChanged(false);
                  });
                },
              );
            }).toList(),
          ),
        ),
    ],
  );
}
    bool gettingLocation = false;

  Future<void> useCurrentLocation() async {
    setState(() => gettingLocation = true);

    try {
      bool enabled = await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        throw Exception('ফোনের Location/GPS চালু করুন');
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('লোকেশন অনুমতি দেওয়া হয়নি');
      }

      Position position = await Geolocator.getCurrentPosition();

      if (!mounted) return;

      fromController.text =
          'অবস্থান: ${position.latitude}, ${position.longitude}';

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('বর্তমান অবস্থান নেওয়া হয়েছে')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => gettingLocation = false);
    }
  }

  void startRide() {
    final from = fromController.text.trim();
    final to = toController.text.trim();

    if (from.isEmpty || to.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('বর্তমান অবস্থান ও গন্তব্য লিখুন'),
        ),
      );
      return;
    }

    openPage(
      context,
      LocationPage(
        pickup: from,
        destination: to,
      ),
    );
  }

  @override
  void dispose() {
   rideSubscription?.cancel();

   fromController.dispose();
   toController.dispose();

    super.dispose();
  }
  
  @override
  void initState() {
   super.initState();

   final user = FirebaseAuth.instance.currentUser;

   if (user == null) return;

   rideSubscription = db
      .collection('booking')
      .where('passengerId', isEqualTo: user.uid)
      .snapshots()
      .listen((snapshot) {
    if (firstRideSnapshot) {
      for (final doc in snapshot.docs) {
        final status = doc.data()['status'] ?? 'requested';

        NotificationService.lastRideStatus[doc.id] = status;
      }

      firstRideSnapshot = false;
      return;
    }

    for (final change in snapshot.docChanges) {
    final status =
      change.doc.data()?['status'] ?? 'requested';

    if (change.type == DocumentChangeType.added) {
      NotificationService.lastRideStatus[change.doc.id] =
        status;
    }

    if (change.type == DocumentChangeType.modified) {
      NotificationService.showRideStatus(
        change.doc.id,
        status,
       );
      }
     }
  });
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chakaria Taxi'),
        actions: [
          IconButton(
            onPressed: () => openPage(context, const NotificationsPage()),
            icon: const Icon(Icons.notifications_none),
          ),
          IconButton(
            onPressed: () => openPage(context, const ProfilePage()),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [green, Color(0xFF36B879)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'আপনার যাত্রা কোথায়?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 22),
           buildLocationField(
           controller: fromController,
           label: 'বর্তমান অবস্থান',
           hint: 'গ্রাম, পাড়া, বাজার, হাসপাতাল বা স্কুল লিখুন',
           showSuggestions: showPickupSuggestions,
           suggestions: filteredPickups,
           onSuggestionVisibilityChanged: (value) {
            setState(() {
             showPickupSuggestions = value;
            });
          },
         ),

                    TextButton.icon(
            onPressed: gettingLocation ? null : useCurrentLocation,
            icon: gettingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              gettingLocation
                  ? 'অবস্থান নেওয়া হচ্ছে...'
                  : 'আমার বর্তমান অবস্থান ব্যবহার করুন',
            ),
          ),
          const SizedBox(height: 14),   
          buildLocationField(
           controller: toController,
           label: 'গন্তব্য লিখুন',
           hint: 'গ্রাম, পাড়া, বাজার, হাসপাতাল বা স্কুল লিখুন',
           showSuggestions: showDestinationSuggestions,
           suggestions: filteredDestinations,
           onSuggestionVisibilityChanged: (value) {
            setState(() {
             showDestinationSuggestions = value;
            });
           },
          ),

          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: startRide,
            icon: const Icon(Icons.search),
            label: const Text('যাত্রা শুরু করুন'),
          ),
          const SizedBox(height: 25),
          const Text(
            'অন্যান্য সেবা',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          MenuTile('রাইড ইতিহাস', Icons.history,
              () => openPage(context, const HistoryPage())),
          MenuTile('পেমেন্ট', Icons.payment,
              () => openPage(context, const PaymentsPage())),
          MenuTile('প্রোফাইল', Icons.person,
              () => openPage(context, const ProfilePage())),
          MenuTile('সহায়তা', Icons.support_agent,
              () => openPage(context, const SupportPage())),
        ],
      ),
    );
  }
}

class LocationPage extends StatefulWidget {
  final String pickup;
  final String destination;

  const LocationPage({
    super.key,
    required this.pickup,
    required this.destination,
  });

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  static const LatLng chakariaLocation =
      LatLng(21.7595, 92.0776);

  final MapController mapController = MapController();

  google_maps.GoogleMapController? googleMapController;

  LatLng? pickupPoint;
  LatLng? destinationPoint;

  List<LatLng> routePoints = [];

  Set<google_maps.Marker> googleMarkers = {};
  Set<google_maps.Polyline> googlePolylines = {};

  double? routeDistanceKm;

  bool loading = true;
  String mapMessage = '';

  @override
  void initState() {
    super.initState();
    loadRoute();
  }

  // Latitude ও Longitude বের করা
  LatLng? parseCoordinates(String value) {
    final match = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*[,،]\s*(-?\d+(?:\.\d+)?)',
    ).firstMatch(value);

    if (match == null) return null;

    final lat = double.tryParse(match.group(1)!);
    final lon = double.tryParse(match.group(2)!);

    if (lat == null || lon == null) return null;

    if (lat < -90 || lat > 90 ||
        lon < -180 || lon > 180) {
      return null;
    }

    return LatLng(lat, lon);
  }

  // জায়গার নাম দিয়ে লোকেশন খোঁজা 
Future<LatLng?> searchLocation(String place) async {
  final searchName = place.trim();

  if (searchName.isEmpty) return null;

  // সরাসরি Latitude, Longitude দিলে
  final directPoint = parseCoordinates(searchName);
  if (directPoint != null) return directPoint;

  // Google Places API
  const googlePlacesApiKey =
      String.fromEnvironment('GOOGLE_PLACES_API_KEY');

  if (googlePlacesApiKey.isNotEmpty) {
    try {
      final url = Uri.https(
        'places.googleapis.com',
        '/v1/places:searchText',
      );

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': googlePlacesApiKey,
          'X-Goog-FieldMask': 'places.location',
        },
        body: jsonEncode({
          'textQuery': '$searchName, Bangladesh',
          'regionCode': 'bd',
          'languageCode': 'bn',
          'pageSize': 5,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final places = data['places'];

        if (places is List && places.isNotEmpty) {
          final location = places.first['location'];

          if (location != null) {
            final lat = double.tryParse(
              location['latitude'].toString(),
            );
            final lon = double.tryParse(
              location['longitude'].toString(),
            );

            if (lat != null && lon != null) {
              return LatLng(lat, lon);
            }
          }
        }
      } else {
        debugPrint(
          'Google Places error: ${response.statusCode} '
          '${response.body}',
        );
      }
    } catch (e) {
      debugPrint('Google Places error: $e');
    }
  }

  // Google-এ না পেলে Nominatim
  try {
    final url = Uri.https(
      'nominatim.openstreetmap.org',
      '/search',
      {
        'q': '$searchName, Bangladesh',
        'format': 'jsonv2',
        'limit': '5',
        'countrycodes': 'bd',
      },
    );

    final response = await http.get(
      url,
      headers: {
        'User-Agent': 'ChakariaTaxiPassenger/1.0',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      final results = jsonDecode(response.body);

      if (results is List && results.isNotEmpty) {
        final item = results.first;

        final lat = double.tryParse(item['lat'].toString());
        final lon = double.tryParse(item['lon'].toString());

        if (lat != null && lon != null) {
          return LatLng(lat, lon);
        }
      }
    }
  } catch (e) {
    debugPrint('Nominatim error: $e');
  }

  // Nominatim-এ না পেলে Photon
  try {
    final url = Uri.https(
      'photon.komoot.io',
      '/api/',
      {
        'q': '$searchName, Bangladesh',
        'limit': '5',
        'lang': 'en',
      },
    );

    final response = await http.get(
      url,
      headers: {
        'User-Agent': 'ChakariaTaxiPassenger/1.0',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final features = data['features'];

      if (features is List) {
        for (final feature in features) {
          final properties = feature['properties'];

          if (properties['countrycode'] != 'BD') {
            continue;
          }

          final coordinates =
              feature['geometry']['coordinates'];

          if (coordinates is List &&
              coordinates.length >= 2) {
            final lon = double.tryParse(
              coordinates[0].toString(),
            );
            final lat = double.tryParse(
              coordinates[1].toString(),
            );

            if (lat != null && lon != null) {
              return LatLng(lat, lon);
            }
          }
        }
      }
    }
  } catch (e) {
    debugPrint('Photon error: $e');
  }

  return null;
}
  
  // Google Routes প্রথমে, OSRM ব্যাকআপ
  Future<void> loadRoute() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      mapMessage = '';
      routePoints = [];
      routeDistanceKm = null;
    });

    // Google-এর Encoded Polyline Decode
    List<LatLng> decodePolyline(String encoded) {
      final List<LatLng> points = [];
      int index = 0;
      int lat = 0;
      int lng = 0;

      while (index < encoded.length) {
        int result = 0;
        int shift = 0;
        int b;

        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);

        final dlat =
            (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        lat += dlat;

        result = 0;
        shift = 0;

        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);

        final dlng =
            (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        lng += dlng;

        points.add(
          LatLng(lat / 1e5, lng / 1e5),
        );
      }

      return points;
    }

    try {
      final start = await searchLocation(widget.pickup);
      final end = await searchLocation(widget.destination);

      if (!mounted) return;

      if (start == null || end == null) {
        setState(() {
          pickupPoint = start;
          destinationPoint = end;
          loading = false;
          mapMessage = 'অবস্থান খুঁজে পাওয়া যায়নি। জায়গার নাম যাচাই করুন।';
        });
        return;
      }

      List<LatLng> points = [];
      double? distanceKm;

      const googleApiKey =
          String.fromEnvironment('GOOGLE_PLACES_API_KEY');

      // প্রথমে Google Routes
      if (googleApiKey.isNotEmpty) {
        try {
          final url = Uri.parse(
            'https://routes.googleapis.com/directions/v2:computeRoutes',
          );

          final response = await http.post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': googleApiKey,
              'X-Goog-FieldMask':
                  'routes.distanceMeters,routes.duration,'
                  'routes.polyline.encodedPolyline',
            },
            body: jsonEncode({
              'origin': {
                'location': {
                  'latLng': {
                    'latitude': start.latitude,
                    'longitude': start.longitude,
                  },
                },
              },
              'destination': {
                'location': {
                  'latLng': {
                    'latitude': end.latitude,
                    'longitude': end.longitude,
                  },
                },
              },
              'travelMode': 'DRIVE',
              'routingPreference': 'TRAFFIC_UNAWARE',
              'polylineQuality': 'OVERVIEW',
              'languageCode': 'bn',
              'units': 'METRIC',
            }),
          ).timeout(const Duration(seconds: 30));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final routes = data['routes'];

            if (routes is List && routes.isNotEmpty) {
              final route = routes.first;
              final encoded =
                  route['polyline']['encodedPolyline'];

              points = decodePolyline(encoded);

              distanceKm =
                  (route['distanceMeters'] as num).toDouble() /
                  1000;
            }
          } else {
            debugPrint(
              'Google Routes error: ${response.statusCode} '
              '${response.body}',
            );
          }
        } catch (e) {
          debugPrint('Google Routes error: $e');
        }
      }

      // Google ব্যর্থ হলে OSRM
      if (points.isEmpty || distanceKm == null) {
        final routeUrl = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/'
          '${start.longitude},${start.latitude};'
          '${end.longitude},${end.latitude}'
          '?overview=full&geometries=geojson',
        );

        final response = await http.get(routeUrl)
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          throw Exception('Route পাওয়া যায়নি');
        }

        final routeData = jsonDecode(response.body);
        final routes = routeData['routes'];

        if (routes is! List || routes.isEmpty) {
          throw Exception('কোনো রাস্তা পাওয়া যায়নি');
        }

        final route = routes.first;
        final coordinates =
            route['geometry']['coordinates'] as List;

        points = coordinates.map((point) {
          return LatLng(
            (point[1] as num).toDouble(),
            (point[0] as num).toDouble(),
          );
        }).toList();

        distanceKm =
            (route['distance'] as num).toDouble() / 1000;
      }

      if (!mounted) return;

      setState(() {
        pickupPoint = start;
        destinationPoint = end;
        routePoints = points;
        routeDistanceKm = distanceKm;
        loading = false;
      });

      // OSM ম্যাপে রুট অনুযায়ী ক্যামেরা
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || routePoints.length < 2) return;

        final bounds = LatLngBounds.fromPoints(routePoints);

        mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(45),
          ),
        );
      });
    } catch (e) {
      debugPrint('Load route error: $e');

      if (!mounted) return;

      setState(() {
        loading = false;
        mapMessage =
            'রাস্তা দেখানো যাচ্ছে না। ইন্টারনেট সংযোগ পরীক্ষা করুন।';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ম্যাপ ও লোকেশন'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),

      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: mapController,
                  options: const MapOptions(
                    initialCenter: chakariaLocation,
                    initialZoom: 12,
                  ),

                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.chakariataxi.passenger',
                    ),

                    // রাস্তার সবুজ লাইন
                    if (routePoints.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: routePoints,
                            strokeWidth: 5,
                            color: green,
                          ),
                        ],
                      ),

                    // অবস্থান ও গন্তব্যের Marker
                    MarkerLayer(
                      markers: [
                        if (pickupPoint != null)
                          Marker(
                            point: pickupPoint!,
                            width: 120,
                            height: 65,
                            child: const Column(
                              children: [
                                Icon(
                                  Icons.my_location,
                                  color: Colors.green,
                                  size: 35,
                                ),
                                Text(
                                  'আপনার অবস্থান',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    backgroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (destinationPoint != null)
                          Marker(
                            point: destinationPoint!,
                            width: 100,
                            height: 65,
                            child: const Column(
                              children: [
                                Icon(
                                  Icons.location_on,
                                  color: Colors.red,
                                  size: 38,
                                ),
                                Text(
                                  'গন্তব্য',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    backgroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),

                // Loading
                if (loading)
                  const Center(
                    child: CircularProgressIndicator(),
                  ),

                // Error message
                if (mapMessage.isNotEmpty)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 12,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          mapMessage,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // যাত্রার তথ্য
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'আপনার যাত্রার তথ্য',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.my_location,
                    color: green,
                  ),
                  title: const Text('বর্তমান অবস্থান'),
                  subtitle: Text(widget.pickup),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.location_on,
                    color: Colors.red,
                  ),
                  title: const Text('গন্তব্য'),
                  subtitle: Text(widget.destination),
                ),

                if (routeDistanceKm != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.route,
                            color: green,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'রাস্তার দূরত্ব:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${routeDistanceKm!.toStringAsFixed(2)} কিমি',
                            style: const TextStyle(
                              color: green,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                FilledButton(
                  onPressed: () {
                    openPage(
                      context,
                      VehiclePage(
                        pickup: widget.pickup,
                        destination: widget.destination,
                      ),
                    );
                  },
                  child: const Text('গাড়ি নির্বাচন'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class VehiclePage extends StatelessWidget {
  final String pickup;
  final String destination;

  const VehiclePage({
    super.key,
    required this.pickup,
    required this.destination,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('যানবাহন নির্বাচন')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            vehicleTile(context, 'কার', Icons.directions_car),
            vehicleTile(context, 'CNG', Icons.local_taxi),
            vehicleTile(context, 'ইজিবাইক', Icons.electric_rickshaw),
            vehicleTile(context, 'বাইক', Icons.two_wheeler),
          ],
        ),
      );

  Widget vehicleTile(BuildContext context, String name, IconData icon) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: green, size: 32),
        title: Text(name),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openPage(
          context,
          FarePage(
            pickup: pickup,
            destination: destination,
            vehicle: name,
          ),
        ),
      ),
    );
  }
}

class FarePage extends StatelessWidget {
  final String pickup;
  final String destination;
  final String vehicle;

  const FarePage({
    super.key,
    required this.pickup,
    required this.destination,
    required this.vehicle,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ভাড়ার বিবরণ')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.receipt_long, size: 65, color: green),
              const SizedBox(height: 20),
              Text('বর্তমান অবস্থান: $pickup'),
              const SizedBox(height: 12),
              Text('গন্তব্য: $destination'),
              const SizedBox(height: 12),
              Text('যানবাহন: $vehicle'),
              const SizedBox(height: 20),
              const Text('আনুমানিক ভাড়া পরবর্তীতে যুক্ত করা হবে।'),
              const Spacer(),
              FilledButton(
                onPressed: () => openPage(
                  context,
                  PaymentPage(
                    pickup: pickup,
                    destination: destination,
                    vehicle: vehicle,
                  ),
                ),
                child: const Text('পেমেন্ট নির্বাচন'),
              ),
            ],
          ),
        ),
      );
}

class PaymentPage extends StatelessWidget {
  final String pickup;
  final String destination;
  final String vehicle;

  const PaymentPage({
    super.key,
    required this.pickup,
    required this.destination,
    required this.vehicle,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('পেমেন্ট পদ্ধতি')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            paymentTile(context, 'Cash'),
            paymentTile(context, 'bKash'),
            paymentTile(context, 'Nagad'),
          ],
        ),
      );

  Widget paymentTile(BuildContext context, String name) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.payment, color: green),
        title: Text(name),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openPage(
          context,
          BookingPage(
            pickup: pickup,
            destination: destination,
            vehicle: vehicle,
            payment: name,
          ),
        ),
      ),
    );
  }
}

class BookingPage extends StatefulWidget {
  final String pickup;
  final String destination;
  final String vehicle;
  final String payment;

  const BookingPage({
    super.key,
    required this.pickup,
    required this.destination,
    required this.vehicle,
    required this.payment,
  });

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  bool loading = false;

  Future<void> confirmBooking() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আগে লগইন করুন')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      final bookingRef = await
   db.collection('booking').add({
        'passengerId': user.uid,
        'pickup': widget.pickup,
        'destination': widget.destination,
        'vehicle': widget.vehicle,
        'payment': widget.payment,
        'status': 'requested',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      openPage(
       context,
       FindingPage(bookingId: bookingRef.id),
      );
    } catch (e) {
      if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('বুকিং সেভ হয়নি: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('বুকিং নিশ্চিতকরণ'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 80,
                color: green,
              ),
              const SizedBox(height: 20),
              Text('যাত্রা: ${widget.pickup} → ${widget.destination}'),
              const SizedBox(height: 12),
              Text('গাড়ি: ${widget.vehicle}'),
              const SizedBox(height: 12),
              Text('পেমেন্ট: ${widget.payment}'),
              const SizedBox(height: 25),
              ElevatedButton(
                onPressed: loading ? null : confirmBooking,
                child: Text(
                  loading ? 'অপেক্ষা করুন...' : 'বুকিং নিশ্চিত করুন',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FindingPage extends StatelessWidget {
  final String bookingId;

  const FindingPage({
    super.key,
    required this.bookingId,
  });

  Future<void> cancelRide(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আগে লগইন করুন')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('রাইড বাতিল করবেন?'),
          content: const Text(
            'আপনি কি নিশ্চিতভাবে এই রাইডটি বাতিল করতে চান?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('না'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('হ্যাঁ, বাতিল করুন'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final bookingRef = db.collection('booking').doc(bookingId);

      await db.runTransaction((transaction) async {
        final bookingSnapshot =
            await transaction.get(bookingRef);

        if (!bookingSnapshot.exists) {
          throw Exception('বুকিং পাওয়া যায়নি');
        }

        final ride = bookingSnapshot.data()!;

        if (ride['passengerId'] != user.uid) {
          throw Exception('এই বুকিং বাতিল করার অনুমতি নেই');
        }

        final status = ride['status'];

        if (status != 'requested' && status != 'accepted') {
          throw Exception('এই রাইড এখন বাতিল করা যাবে না');
        }

        transaction.update(bookingRef, {
          'status': 'cancelled',
          'cancelledBy': 'passenger',
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আপনার রাইড বাতিল হয়েছে'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('রাইড বাতিল করা যায়নি: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('রাইডের বর্তমান অবস্থা'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),

      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: db.collection('booking').doc(bookingId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text('রাইডের তথ্য পাওয়া যাচ্ছে না।'),
            );
          }

          final ride = snapshot.data!.data();

          if (ride == null) {
            return const Center(
              child: Text('বুকিং পাওয়া যায়নি।'),
            );
          }

          final status = ride['status'] ?? 'requested';
          
          final latitude = ride['currentLatitude'];
          final longitude = ride['currentLongitude'];

          final hasDriverLocation =
              latitude is num && longitude is num;

          String message = 'ড্রাইভার খোঁজা হচ্ছে';
          IconData rideIcon = Icons.search;

          if (status == 'accepted') {
            message = 'ড্রাইভার আপনার বুকিং গ্রহণ করেছেন';
            rideIcon = Icons.check_circle;
          } else if (status == 'started') {
            message = 'আপনার যাত্রা চলছে';
            rideIcon = Icons.directions_car;
          } else if (status == 'completed') {
            message = 'আপনার যাত্রা সম্পন্ন হয়েছে';
            rideIcon = Icons.task_alt;
          } else if (status == 'cancelled') {
            message = 'বুকিং বাতিল হয়েছে';
            rideIcon = Icons.cancel;
          }

          final showDriver = status == 'accepted' ||
              status == 'started' ||
              status == 'completed';

          final canCancel =
              status == 'requested' || status == 'accepted';

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 20),

              Icon(
                rideIcon,
                size: 85,
                color: green,
              ),

              const SizedBox(height: 20),

              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 25),

              if (status == 'started' && hasDriverLocation) ...[
                const SizedBox(height: 16),

                SizedBox(
                  height: 280,
                  child: FlutterMap(
                    key: ValueKey('${latitude}_${longitude}'),
                    options: MapOptions(
                      initialCenter: LatLng(
                        latitude.toDouble(),
                        longitude.toDouble(),
                      ),
                      initialZoom: 16,
                      keepAlive: true,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName:
                            'com.chakariataxi.passenger',
                      ),

                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(
                              latitude.toDouble(),
                              longitude.toDouble(),
                            ),
                            width: 120,
                            height: 70,
                            child: const Column(
                              children: [
                                Icon(
                                  Icons.local_taxi,
                                  color: green,
                                  size: 38,
                                ),
                                Text(
                                  'আপনার ড্রাইভার',
                                  style: TextStyle(
                                    backgroundColor: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else if (status == 'started') ...[
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'ড্রাইভারের লোকেশন পাওয়া যাচ্ছে...',
                  ),
                ),
              ],

              // যাত্রার বিবরণ
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'যাত্রার বিবরণ',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      ListTile(
                        leading: const Icon(
                          Icons.my_location,
                          color: green,
                        ),
                        title: const Text('বর্তমান অবস্থান'),
                        subtitle: Text(ride['pickup'] ?? ''),
                      ),

                      ListTile(
                        leading: const Icon(
                          Icons.location_on,
                          color: Colors.red,
                        ),
                        title: const Text('গন্তব্য'),
                        subtitle: Text(ride['destination'] ?? ''),
                      ),

                      ListTile(
                        leading: const Icon(
                          Icons.directions_car,
                          color: green,
                        ),
                        title: const Text('নির্বাচিত গাড়ি'),
                        subtitle: Text(ride['vehicle'] ?? ''),
                      ),
                    ],
                  ),
                ),
              ),

              // ড্রাইভারের তথ্য
              if (showDriver) ...[
                const SizedBox(height: 16),

                Card(
                  color: const Color(0xFFE8F5EC),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'আপনার ড্রাইভারের তথ্য',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: green,
                          ),
                        ),

                        const SizedBox(height: 15),

                        ListTile(
                          leading: const Icon(
                            Icons.person,
                            color: green,
                          ),
                          title: const Text('ড্রাইভারের নাম'),
                          subtitle: Text(
                            ride['driverName'] ?? 'তথ্য পাওয়া যায়নি',
                          ),
                        ),

                        ListTile(
                          leading: const Icon(
                            Icons.phone,
                            color: green,
                          ),
                          title: const Text('ফোন নম্বর'),
                          subtitle: Text(
                            ride['driverPhone'] ?? 'তথ্য পাওয়া যায়নি',
                          ),
                        ),

                        ListTile(
                          leading: const Icon(
                            Icons.directions_car,
                            color: green,
                          ),
                          title: const Text('গাড়ির ধরন'),
                          subtitle: Text(
                            ride['vehicleType'] ?? '',
                          ),
                        ),

                        ListTile(
                          leading: const Icon(
                            Icons.confirmation_number,
                            color: green,
                          ),
                          title: const Text('গাড়ির নম্বর'),
                          subtitle: Text(
                            ride['vehicleNumber'] ?? 'তথ্য পাওয়া যায়নি',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // রেটিং
              if (status == 'completed' &&
                  ride['rated'] != true) ...[
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      openPage(
                        context,
                        RatingPage(bookingId: bookingId),
                      );
                    },
                    icon: const Icon(Icons.star),
                    label: const Text('ড্রাইভারকে রেটিং দিন'),
                  ),
                ),
              ],

              // রাইড বাতিল
              if (canCancel) ...[
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => cancelRide(context),
                    icon: const Icon(
                      Icons.cancel,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'রাইড বাতিল করুন',
                      style: TextStyle(color: Colors.red),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.all(14),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              FilledButton.icon(
                onPressed: () {
                  openPage(context, const HistoryPage());
                },
                icon: const Icon(Icons.history),
                label: const Text('রাইড ইতিহাস'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  String statusText(String status) {
    switch (status) {
      case 'requested':
        return 'নতুন বুকিং';
      case 'accepted':
        return 'ড্রাইভার রাইড গ্রহণ করেছেন';
      case 'started':
        return 'যাত্রা চলছে';
      case 'completed':
        return 'যাত্রা সম্পন্ন';
      case 'cancelled':
        return 'রাইড বাতিল';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const BasicPage(
        title: 'রাইড ইতিহাস',
        message: 'ইতিহাস দেখতে আগে লগইন করুন।',
        icon: Icons.history,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('রাইড ইতিহাস'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: db
            .collection('booking')
            .where('passengerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('রাইড ইতিহাস লোড করা যায়নি।'),
            );
          }

          final rides = snapshot.data?.docs ?? [];

          if (rides.isEmpty) {
            return const Center(
              child: Text('এখনো কোনো রাইড বুকিং নেই।'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rides.length,
            itemBuilder: (context, index) {
              final ride = rides[rides.length - 1 - index]
                  .data() as Map<String, dynamic>;

              final status =
                  (ride['status'] ?? '').toString();

              final cancelledBy =
                  (ride['cancelledBy'] ?? '').toString();

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${ride['pickup'] ?? ''} → ${ride['destination'] ?? ''}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),

                      const SizedBox(height: 14),

                      Text(
                        'বর্তমান অবস্থা: ${statusText(status)}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: status == 'cancelled'
                              ? Colors.red
                              : status == 'completed'
                                  ? Colors.green
                                  : green,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'গাড়ি: ${ride['vehicle'] ?? 'তথ্য নেই'}',
                      ),

                      const SizedBox(height: 6),

                      Text(
                        'পেমেন্ট: ${ride['payment'] ?? 'তথ্য নেই'}',
                      ),

                      if (status == 'cancelled') ...[
                        const SizedBox(height: 10),
                        Text(
                          cancelledBy == 'driver'
                              ? 'বাতিল করেছেন: ড্রাইভার'
                              : cancelledBy == 'passenger'
                                  ? 'বাতিল করেছেন: যাত্রী'
                                  : 'বাতিলকারীর তথ্য নেই',
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],

                      if ((ride['driverName'] ?? '')
                          .toString()
                          .isNotEmpty) ...[
                        const Divider(height: 24),

                        const Text(
                          'ড্রাইভারের তথ্য',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: green,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'নাম: ${ride['driverName']}',
                        ),

                        Text(
                          'ফোন: ${ride['driverPhone'] ?? 'তথ্য নেই'}',
                        ),

                        Text(
                          'গাড়ির ধরন: ${ride['vehicleType'] ?? 'তথ্য নেই'}',
                        ),

                        Text(
                          'গাড়ির নম্বর: ${ride['vehicleNumber'] ?? 'তথ্য নেই'}',
                        ),
                      ],

                      if (ride['rated'] == true) ...[
                        const Divider(height: 24),

                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${ride['rating'] ?? 0}/5',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),

                        if ((ride['review'] ?? '')
                            .toString()
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'আপনার মন্তব্য: ${ride['review']}',
                          ),
                        ],
                      ] else if (status == 'completed') ...[
                        const SizedBox(height: 10),
                        const Text(
                          'এখনো রেটিং দেওয়া হয়নি।',
                          style: TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const BasicPage(
        title: 'পেমেন্ট',
        message: 'পেমেন্ট দেখতে আগে লগইন করুন।',
        icon: Icons.account_balance_wallet,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('পেমেন্ট ইতিহাস'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: db
            .collection('booking')
            .where('passengerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('পেমেন্টের তথ্য লোড করা যায়নি।'),
            );
          }

          final payments = snapshot.data?.docs ?? [];

          if (payments.isEmpty) {
            return const Center(
              child: Text('এখনো কোনো পেমেন্ট তথ্য নেই।'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: payments.length,
            itemBuilder: (context, index) {
              final data = payments[index].data()
                  as Map<String, dynamic>;

              return Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.account_balance_wallet,
                    color: green,
                  ),
                  title: Text(
                    data['payment'] ?? 'অজানা পেমেন্ট',
                  ),
                  subtitle: Text(
                    '${data['pickup'] ?? ''} → ${data['destination'] ?? ''}',
                  ),
                  trailing: Text(
                    data['status'] ?? '',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    openPage(context, const WelcomePage());
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const BasicPage(
        title: 'প্রোফাইল',
        message: 'প্রোফাইল দেখতে আগে লগইন করুন।',
        icon: Icons.person,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('আমার প্রোফাইল'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: db.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          final data =
              snapshot.data?.data() as Map<String, dynamic>?;

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 45,
                  backgroundColor: green,
                  child: Icon(
                    Icons.person,
                    size: 50,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 25),
                ListTile(
                  leading: const Icon(Icons.person_outline, color: green),
                  title: const Text('নাম'),
                  subtitle: Text(data?['name'] ?? 'নাম পাওয়া যায়নি'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.phone, color: green),
                  title: const Text('ফোন নম্বর'),
                  subtitle: Text(data?['phone'] ?? user.phoneNumber ?? ''),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.verified_user, color: green),
                  title: const Text('অ্যাকাউন্ট'),
                  subtitle: const Text('লগইন করা আছে'),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => logout(context),
                    icon: const Icon(Icons.logout),
                    label: const Text('লগআউট'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(15),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  final messageController = TextEditingController();

  bool loading = false;

  String selectedCategory = 'রাইড সংক্রান্ত সমস্যা';

  final List<String> categories = [
    'রাইড সংক্রান্ত সমস্যা',
    'ড্রাইভার সংক্রান্ত অভিযোগ',
    'ভাড়া সংক্রান্ত সমস্যা',
    'পেমেন্ট সমস্যা',
    'অ্যাপ সংক্রান্ত সমস্যা',
    'অন্যান্য',
  ];

  Future<void> sendMessage() async {
    final user = FirebaseAuth.instance.currentUser;
    final message = messageController.text.trim();

    if (user == null || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সমস্যার বিবরণ লিখুন'),
        ),
      );
      return;
    }

    setState(() => loading = true);

    try {
      await db.collection('support').add({
        'userId': user.uid,
        'phone': user.phoneNumber ?? '',
        'category': selectedCategory,
        'message': message,
        'status': 'new',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      messageController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আপনার অভিযোগ জমা হয়েছে'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('বার্তা পাঠানো যায়নি: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('সহায়তা কেন্দ্র'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.support_agent,
              size: 75,
              color: green,
            ),
            const SizedBox(height: 20),

            const Text(
              'আপনার সমস্যার কথা জানান',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            const Text('সমস্যার ধরন নির্বাচন করুন'),

            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              value: selectedCategory,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ),
              items: categories.map((category) {
                return DropdownMenuItem<String>(
                  value: category,
                  child: Text(category),
                );
              }).toList(),
              onChanged: loading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          selectedCategory = value;
                        });
                      }
                    },
            ),

            const SizedBox(height: 20),

            TextField(
              controller: messageController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'আপনার সমস্যা এখানে লিখুন...',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: loading ? null : sendMessage,    
              icon: const Icon(Icons.send),
              label: Text(
                loading ? 'পাঠানো হচ্ছে...' : 'বার্তা পাঠান',
              ),
            ),
           TextButton.icon(
            onPressed: () {
             Navigator.push(
              context,
               MaterialPageRoute(
                builder: (context) => const 
              MyComplaintsPage(),
                ),
               );
              },
              icon: const Icon(Icons.history),
              label: const Text('আমার অভিযোগসমূহ'),
             ),
            ]
           ),
          ),
         );
        }
}

class MyComplaintsPage extends StatefulWidget {
  const MyComplaintsPage({super.key});

  @override
  State<MyComplaintsPage> createState() =>
      _MyComplaintsPageState();
}

class _MyComplaintsPageState
    extends State<MyComplaintsPage> {

  String statusText(String status) {
    switch (status) {
      case 'new':
        return 'নতুন অভিযোগ';
      case 'pending':
        return 'পর্যালোচনাধীন';
      case 'resolved':
        return 'সমাধান হয়েছে';
      default:
        return 'অবস্থা জানা যায়নি';
    }
  }

  Color statusColor(String status) {
    switch (status) {
      case 'new':
        return Colors.blue;
      case 'pending':
        return Colors.orange;
      case 'resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('আগে লগইন করুন'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('আমার অভিযোগসমূহ'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('support')
            .where('userId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('অভিযোগ লোড করা যায়নি'),
            );
          }

          if (!snapshot.hasData ||
              snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('আপনার কোনো অভিযোগ পাওয়া যায়নি'),
            );
          }

          final complaints = snapshot.data!.docs.toList();

          complaints.sort((a, b) {
            final aTime = a.data()['createdAt'];
            final bTime = b.data()['createdAt'];

            final aDate = aTime is Timestamp
                ? aTime.toDate()
                : DateTime(2000);

            final bDate = bTime is Timestamp
                ? bTime.toDate()
                : DateTime(2000);

            return bDate.compareTo(aDate);
          });

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: complaints.length,
            itemBuilder: (context, index) {
              final data = complaints[index].data();

              final category = data['category'] ?? 'অন্যান্য';
              final message = data['message'] ?? '';
              final status = data['status'] ?? 'new';

              final createdAt = data['createdAt'];
              final date = createdAt is Timestamp
                  ? createdAt.toDate()
                  : null;

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(message),
                      const Divider(height: 24),
                      Text(
                        date == null
                            ? 'তারিখ পাওয়া যায়নি'
                            : 'তারিখ: ${date.day}/${date.month}/${date.year}',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Text('অবস্থা: '),
                          Text(
                            statusText(status),
                            style: TextStyle(
                              color: statusColor(status),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const BasicPage(
        title: 'নোটিফিকেশন',
        message: 'নোটিফিকেশন দেখতে আগে লগইন করুন।',
        icon: Icons.notifications,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('নোটিফিকেশন'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: db
         .collection('notifications')
         .where('userid', isEqualTo: user.uid)
         .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
           return Center(
            child: Padding(
             padding: const EdgeInsets.all(16),
              child: Text(
               'Error: ${snapshot.error}',
                 textAlign: TextAlign.center,
               ),
              ),
            );
          }

          final notices =
              List<QueryDocumentSnapshot>.from(
            snapshot.data?.docs ?? [],
          );

          notices.sort((a, b) {
            final aData =
                a.data() as Map<String, dynamic>;
            final bData =
                b.data() as Map<String, dynamic>;

            final aTime =
                aData['createdat'] is Timestamp
                    ? (aData['createdat'] as Timestamp)
                        .millisecondsSinceEpoch
                    : 0;

            final bTime =
                bData['createdat'] is Timestamp
                    ? (bData['createdat'] as Timestamp)
                        .millisecondsSinceEpoch
                    : 0;

            return bTime.compareTo(aTime);
          });

          if (notices.isEmpty) {
            return const Center(
              child: Text('এখনো কোনো নোটিফিকেশন নেই।'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notices.length,
            itemBuilder: (context, index) {
              final notice = notices[index];
              final data =
                  notice.data() as Map<String, dynamic>;

              final isRead = data['isread'] == true;

              return Card(
                color: isRead
                    ? null
                    : green.withValues(alpha: 0.08),
                child: ListTile(
             leading: Icon(
                    isRead
                        ? Icons.notifications
                        : Icons.notifications_active,
                    color: green,
                  ),
                  title: Text(
                    data['title']?.toString() ??
                        'নতুন নোটিফিকেশন',
                    style: TextStyle(
                      fontWeight: isRead
                          ? FontWeight.normal
                          : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    data['message']?.toString() ?? '',
                  ),
                  trailing: isRead
                      ? const Icon(Icons.done)
                      : const Icon(
                          Icons.circle,
                          color: green,
                          size: 10,
                        ),
                  onTap: () async {
                    if (!isRead) {
                      await db
                          .collection('notifications')
                          .doc(notice.id)
                          .update({
                        'isread': true,
                      });
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class FormPage extends StatelessWidget {
  final String title;
  final String label;
  final String button;
  final Widget next;
  final bool phone;

  const FormPage({
    super.key,
    required this.title,
    required this.label,
    required this.button,
    required this.next,
    this.phone = false,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              TextField(
                keyboardType:
                    phone ? TextInputType.phone : TextInputType.text,
                decoration: InputDecoration(
                  labelText: label,
                  prefixText: phone ? '+880 ' : null,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => openPage(context, next),
                child: Text(button),
              ),
            ],
          ),
        ),
      );
}

class BasicPage extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final String button;
  final Widget? next;

  const BasicPage({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.button = 'ফিরে যান',
    this.next,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 78, color: green),
                const SizedBox(height: 20),
                Text(title,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () {
                    if (next != null) {
                      openPage(context, next!);
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: Text(button),
                ),
              ],
            ),
          ),
        ),
      );
}

class MenuTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const MenuTile(this.title, this.icon, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: green),
          title: Text(title),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}

class RatingPage extends StatefulWidget {
  final String bookingId;

  const RatingPage({super.key, required this.bookingId});

  @override
  State<RatingPage> createState() => _RatingPageState();
}

class _RatingPageState extends State<RatingPage> {
  int rating = 5;
  final TextEditingController reviewController =
      TextEditingController();
  bool loading = false;

  Future<void> submitRating() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    setState(() => loading = true);

    try {
      final bookingRef =
          db.collection('booking').doc(widget.bookingId);

      await db.runTransaction((transaction) async {
        final snapshot = await transaction.get(bookingRef);

        if (!snapshot.exists) {
          throw Exception('রাইড পাওয়া যায়নি');
        }

        final data = snapshot.data()!;

        if (data['passengerId'] != user.uid) {
          throw Exception('আপনি এই রাইডের যাত্রী নন');
        }

        if (data['status'] != 'completed') {
          throw Exception('রাইড সম্পন্ন হয়নি');
        }

        if (data['rated'] == true) {
          throw Exception('আপনি ইতিমধ্যে রেটিং দিয়েছেন');
        }

        transaction.update(bookingRef, {
          'rating': rating,
          'review': reviewController.text.trim(),
          'rated': true,
          'ratedAt': FieldValue.serverTimestamp(),
        });
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আপনার রেটিং জমা হয়েছে')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('সমস্যা: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('রাইড রেটিং')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'আপনার যাত্রা কেমন ছিল?',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  onPressed: loading
                      ? null
                      : () => setState(() => rating = index + 1),
                  icon: Icon(
                    index < rating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 38,
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: reviewController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'আপনার মতামত লিখুন (ঐচ্ছিক)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: loading ? null : submitRating,
                child: Text(
                  loading ? 'জমা হচ্ছে...' : 'রেটিং জমা দিন',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
