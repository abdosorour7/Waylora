import 'package:get/get.dart';

String errorText(Object error) =>
    error.toString().replaceFirst('Exception: ', '').tr;
