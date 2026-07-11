import 'package:flutter/material.dart';

final class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    this.title,
    this.actions = const <Widget>[],
    this.leading,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.padding = EdgeInsets.zero,
    this.useSafeArea = true,
    this.resizeToAvoidBottomInset,
    super.key,
  });

  final Widget body;
  final String? title;
  final List<Widget> actions;
  final Widget? leading;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final EdgeInsetsGeometry padding;
  final bool useSafeArea;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(padding: padding, child: body);
    if (useSafeArea) {
      content = SafeArea(child: content);
    }

    final hasAppBar = title != null || leading != null || actions.isNotEmpty;
    return Scaffold(
      appBar: hasAppBar
          ? AppBar(
              title: title == null ? null : Text(title!),
              leading: leading,
              actions: actions,
            )
          : null,
      body: content,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
    );
  }
}
