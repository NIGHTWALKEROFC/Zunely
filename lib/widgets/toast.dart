import 'dart:async';
import 'package:flutter/material.dart';

extension Toast on ScaffoldMessengerState {
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> toast(SnackBar bar) {
    final controller = showSnackBar(SnackBar(
      content: bar.content,
      action: bar.action,
      duration: bar.duration,
      behavior: bar.behavior,
      backgroundColor: bar.backgroundColor,
      margin: bar.margin,
      shape: bar.shape,
    ));
    var closed = false;
    controller.closed.then((_) => closed = true);
    Timer(bar.duration + const Duration(milliseconds: 500), () {
      if (!closed) controller.close();
    });
    return controller;
  }
}
