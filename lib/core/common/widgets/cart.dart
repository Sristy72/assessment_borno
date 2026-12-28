import 'package:flutter/cupertino.dart';

import '../../constants/assets_const.dart';
import '../../utils/app_svg.dart';

class Cart extends StatelessWidget {
  const Cart({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
        decoration: BoxDecoration(
            border: Border.all(color: Color(0xFF0B6DFF)),
            borderRadius: BorderRadius.circular(20)
        ),
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: AppSvg(asset: Images.cart),
        )
    );
  }
}
