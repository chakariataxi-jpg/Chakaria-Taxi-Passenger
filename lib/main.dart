import 'package:flutter/material.dart';

void main() {
  runApp(const ChakariaTaxi());
}

class ChakariaTaxi extends StatelessWidget {
  const ChakariaTaxi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chakaria Taxi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.green,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  final pages = const [
    'ফোন লগইন',
    'OTP যাচাই',
    'রেজিস্ট্রেশন',
    'লোকেশন অনুমতি',
    'ম্যাপ ও লোকেশন',
    'যানবাহন নির্বাচন',
    'ভাড়ার বিবরণ',
    'পেমেন্ট',
    'বুকিং নিশ্চিত',
    'ড্রাইভার খোঁজা',
    'ড্রাইভারের তথ্য',
    'লাইভ ট্র্যাকিং',
    'যাত্রা সম্পন্ন',
    'রেটিং',
    'রাইড ইতিহাস',
    'প্রোফাইল',
    'সহায়তা',
    'নোটিফিকেশন',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chakaria Taxi'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.local_taxi,
              size: 90, color: Colors.green),
          const Text(
            'আপনার যাত্রা হোক নিরাপদ',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          const TextField(
            decoration: InputDecoration(
              labelText: 'আপনার বর্তমান অবস্থান',
              prefixIcon: Icon(Icons.my_location),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const TextField(
            decoration: InputDecoration(
              labelText: 'আপনার গন্তব্য',
              prefixIcon: Icon(Icons.location_on),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          const Text('যানবাহন নির্বাচন করুন',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: const [
              Chip(label: Text('কার')),
              Chip(label: Text('CNG')),
              Chip(label: Text('ইজিবাইক')),
              Chip(label: Text('বাইক')),
            ],
          ),
          const SizedBox(height: 15),
          FilledButton(
            onPressed: () => openPage(context, 'যানবাহন নির্বাচন'),
            child: const Text('গাড়ি খুঁজুন'),
          ),
          const SizedBox(height: 15),
          const Text('অন্যান্য সেবা',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          ...pages.map((page) => Card(
                child: ListTile(
                  leading: const Icon(Icons.arrow_forward,
                      color: Colors.green),
                  title: Text(page),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openPage(context, page),
                ),
              )),
        ],
      ),
    );
  }
}

void openPage(BuildContext context, String title) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => DetailPage(title: title),
    ),
  );
}

class DetailPage extends StatelessWidget {
  final String title;

  const DetailPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_taxi,
                  size: 75, color: Colors.green),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Chakaria Taxi',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 25),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ফিরে যান'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
