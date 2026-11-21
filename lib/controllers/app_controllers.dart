import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Tab yang sedang dibuka (GetX).
class NavController extends GetxController {
  final index = 0.obs;

  void go(int i) => index.value = i;
}

/// Mode tema Sistem / Terang / Gelap (GetX).
class ThemeController extends GetxController {
  final mode = ThemeMode.system.obs;

  void setMode(ThemeMode m) => mode.value = m;
}
