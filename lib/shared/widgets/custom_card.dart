import 'package:material_ui/material_ui.dart';
import '../../../core/constants/ui_constants.dart';

class CustomCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const CustomCard({super.key, required this.child, this.padding, this.onTap});

  @override
  Widget build(BuildContext context) {
    Widget cardChild = Padding(
      padding: padding ?? const EdgeInsets.all(UiConstants.defaultPadding),
      child: child,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(onTap: onTap, child: cardChild)
          : cardChild,
    );
  }
}
