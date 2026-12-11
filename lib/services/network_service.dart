import 'dart:io';
import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

class NetworkService extends GetxService {
  final InternetConnection _connection = InternetConnection();

  final isConnected = true.obs;

  @override
  void onInit() {
    super.onInit();
    _listenToConnection();
  }

  void _listenToConnection() {
    _connection.onStatusChange.listen((status) {
      isConnected.value = status == InternetStatus.connected;
    });
  }

  Future<bool> checkConnection() async {
    try {
      final hasInternet = await _connection.hasInternetAccess;

      isConnected.value = hasInternet;

      if (!hasInternet) {
        showNoInternetMessage();
      }

      return hasInternet;
    } catch (e) {
      isConnected.value = false;
      showNoInternetMessage();
      return false;
    }
  }

  void showNoInternetMessage() {
    if (Get.isSnackbarOpen) return;

    Get.snackbar(
      'No Internet Connection',
      'Please check your internet connection and try again.',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 3),
      margin: const EdgeInsets.all(12),
      icon: const Icon(
        Icons.wifi_off,
        color: Colors.white,
      ),
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
    );
  }

  bool isNetworkError(Object error) {
    if (error is SocketException) {
      return true;
    }

    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'deadline-exceeded';
    }

    if (error is DioException) {
      return error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout;
    }

    return false;
  }
}
