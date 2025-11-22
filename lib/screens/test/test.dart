import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class Company {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String createdAt;
  final String updatedAt;

  Company({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      address: json['address'] ?? '',
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
    );
  }
}

class CompanyService {
  static const String baseUrl = 'http://localhost/mutengesi/public/api';

  static Future<List<Company>> fetchCompanies() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/companies'));
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final List<dynamic> companiesData = data['data'];
        
        return companiesData.map((json) => Company.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load companies. Status: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to fetch companies: $e');
    }
  }
}

class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({super.key});

  @override
  State<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends State<CompaniesScreen> {
  late Future<List<Company>> _futureCompanies;

  @override
  void initState() {
    super.initState();
    _futureCompanies = CompanyService.fetchCompanies();
  }

  void _refreshCompanies() {
    setState(() {
      _futureCompanies = CompanyService.fetchCompanies();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Companies'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshCompanies,
          ),
        ],
      ),
      body: FutureBuilder<List<Company>>(
        future: _futureCompanies,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refreshCompanies,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          } else if (snapshot.hasData) {
            final companies = snapshot.data!;
            
            if (companies.isEmpty) {
              return const Center(
                child: Text('No companies found'),
              );
            }

            return ListView.builder(
              itemCount: companies.length,
              itemBuilder: (context, index) {
                final company = companies[index];
                return Card(
                  margin: const EdgeInsets.all(8),
                  child: ListTile(
                    leading: const Icon(Icons.business, color: Colors.blue),
                    title: Text(
                      company.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Email: ${company.email}'),
                        Text('Phone: ${company.phone}'),
                        Text('Address: ${company.address}'),
                      ],
                    ),
                    trailing: Text('ID: ${company.id}'),
                  ),
                );
              },
            );
          } else {
            return const Center(
              child: Text('No data available'),
            );
          }
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _refreshCompanies,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}