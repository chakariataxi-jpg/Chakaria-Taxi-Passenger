import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ChakariaTaxi());
}

const green = Color(0xFF168A52);

class ChakariaTaxi extends StatelessWidget {
  const ChakariaTaxi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
          await FirebaseAuth.instance.signInWithCredential(credential);
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterPage()),
            );
          }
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

      await FirebaseAuth.instance.signInWithCredential(credential);

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => const RegisterPage(),
          ),
          (route) => false,
        );
      }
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

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) => FormPage(
        title: 'রেজিস্ট্রেশন',
        label: 'আপনার নাম',
        button: 'পরবর্তী',
        next: const PermissionPage(),
      );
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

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
          const TextField(
            decoration: InputDecoration(
              labelText: 'বর্তমান অবস্থান',
              prefixIcon: Icon(Icons.my_location),
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          const TextField(
            decoration: InputDecoration(
              labelText: 'গন্তব্য',
              prefixIcon: Icon(Icons.location_on),
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => openPage(context, const LocationPage()),
            icon: const Icon(Icons.search),
            label: const Text('যাত্রা শুরু করুন'),
          ),
          const SizedBox(height: 25),
          const Text('অন্যান্য সেবা',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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

class LocationPage extends StatelessWidget {
  const LocationPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'ম্যাপ ও লোকেশন',
        message: 'আপনার বর্তমান অবস্থান ও গন্তব্য নিশ্চিত করুন।',
        icon: Icons.map,
        button: 'গাড়ি নির্বাচন',
        next: const VehiclePage(),
      );
}

class VehiclePage extends StatelessWidget {
  const VehiclePage({super.key});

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
}

Widget vehicleTile(BuildContext context, String name, IconData icon) {
  return Card(
    child: ListTile(
      leading: Icon(icon, color: green, size: 32),
      title: Text(name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openPage(context, const FarePage()),
    ),
  );
}

class FarePage extends StatelessWidget {
  const FarePage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'ভাড়ার বিবরণ',
        message: 'আপনার যাত্রার আনুমানিক ভাড়া এখানে দেখানো হবে।',
        icon: Icons.receipt_long,
        button: 'পেমেন্ট নির্বাচন',
        next: const PaymentPage(),
      );
}

class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('পেমেন্ট পদ্ধতি')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            paymentTile(context, 'নগদ টাকা'),
            paymentTile(context, 'বিকাশ'),
            paymentTile(context, 'নগদ'),
          ],
        ),
      );
}

Widget paymentTile(BuildContext context, String name) {
  return Card(
    child: ListTile(
      leading: const Icon(Icons.payment, color: green),
      title: Text(name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openPage(context, const BookingPage()),
    ),
  );
}

class BookingPage extends StatelessWidget {
  const BookingPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'বুকিং নিশ্চিতকরণ',
        message: 'আপনার যাত্রার তথ্য যাচাই করে বুকিং নিশ্চিত করুন।',
        icon: Icons.check_circle_outline,
        button: 'বুকিং নিশ্চিত করুন',
        next: const FindingPage(),
      );
}

class FindingPage extends StatelessWidget {
  const FindingPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'ড্রাইভার খোঁজা হচ্ছে',
        message: 'আপনার কাছাকাছি ড্রাইভার খোঁজা হচ্ছে।',
        icon: Icons.search,
        button: 'পরবর্তী',
        next: const DriverPage(),
      );
}

class DriverPage extends StatelessWidget {
  const DriverPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'ড্রাইভারের তথ্য',
        message: 'ড্রাইভারের নাম, ফোন নম্বর ও গাড়ির তথ্য এখানে থাকবে।',
        icon: Icons.person_pin_circle,
        button: 'লাইভ ট্র্যাকিং',
        next: const TrackingPage(),
      );
}

class TrackingPage extends StatelessWidget {
  const TrackingPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'লাইভ ট্র্যাকিং',
        message: 'এখানে গাড়ির অবস্থান ও যাত্রার ম্যাপ দেখা যাবে।',
        icon: Icons.location_searching,
        button: 'যাত্রা সম্পন্ন',
        next: const CompletePage(),
      );
}

class CompletePage extends StatelessWidget {
  const CompletePage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'যাত্রা সম্পন্ন',
        message: 'আপনার যাত্রা সম্পন্ন হয়েছে। ধন্যবাদ।',
        icon: Icons.task_alt,
        button: 'রেটিং দিন',
        next: const RatingPage(),
      );
}

class RatingPage extends StatelessWidget {
  const RatingPage({super.key});

  @override
  Widget build(BuildContext context) => BasicPage(
        title: 'ড্রাইভার রেটিং',
        message: 'আপনার অভিজ্ঞতা অনুযায়ী রেটিং দিন।',
        icon: Icons.star,
        button: 'রাইড ইতিহাস',
        next: const HistoryPage(),
      );
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) => const BasicPage(
        title: 'রাইড ইতিহাস',
        message: 'আপনার আগের যাত্রাগুলো এখানে দেখা যাবে।',
        icon: Icons.history,
      );
}

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});

  @override
  Widget build(BuildContext context) => const BasicPage(
        title: 'পেমেন্ট',
        message: 'আপনার পেমেন্টের তথ্য এখানে থাকবে।',
        icon: Icons.account_balance_wallet,
      );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const BasicPage(
        title: 'প্রোফাইল',
        message: 'আপনার নাম, ফোন নম্বর ও অ্যাকাউন্টের তথ্য।',
        icon: Icons.person,
      );
}

class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context) => const BasicPage(
        title: 'সহায়তা কেন্দ্র',
        message: 'Chakaria Taxi সহায়তা কেন্দ্রে যোগাযোগ করুন।',
        icon: Icons.support_agent,
      );
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) => const BasicPage(
        title: 'নোটিফিকেশন',
        message: 'আপনার গুরুত্বপূর্ণ বার্তা এখানে দেখা যাবে।',
        icon: Icons.notifications,
      );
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
