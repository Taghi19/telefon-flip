import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:telefon_flip/deep_link.dart';
import 'package:telefon_flip/market_intel.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/ui.dart';

import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/avto/car_analysis.dart';
import 'package:telefon_flip/avto/car_store.dart';
import 'package:telefon_flip/screens/compare_screen.dart';
import 'package:telefon_flip/screens/avto_detail_screen.dart';
void main(){for(final mode in ['full','down','blank'])testWidgets(mode,(t)async{
SharedPreferences.setMockInitialValues({});carCompare.clear();
t.view.physicalSize=Size(430,2100);t.view.devicePixelRatio=1;addTearDown(t.view.reset);
final a=CarListing(id:'101',title:'BMW 320',price:20000,url:'https://turbo.az/autos/101',year:2021,hasVinLabel:true);
final b=CarListing(id:'102',title:'BMW 325',price:22000,url:'https://turbo.az/autos/102',year:2021)..detailsLoaded=true;
analyzeCar(a);carCompare.toggle(a);carCompare.toggle(b);
int calls=0;
await http.runWithClient(()async{
await t.pumpWidget(MaterialApp(theme:buildTheme(AppColors.night),home:CarCompareScreen()));
await t.pumpAndSettle();
final text=t.widgetList<Text>(find.byType(Text)).map((x)=>x.data??'').toList();
print('COMPARE $mode loaded=${a.detailsLoaded} description=${a.description} price=${a.price} flags=${a.redFlags} tail=${text.skip((text.length-10).clamp(0,text.length)).join("|")}');
await t.pumpWidget(MaterialApp(key:UniqueKey(),theme:buildTheme(AppColors.night),home:AvtoDetailScreen(listing:a)));await t.pumpAndSettle();
print('DETAIL $mode calls=$calls flags=${a.redFlags} shown=${find.textContaining("Mühərrik işləmir").evaluate().length}');
final prior=a.redFlags.length;analyzeCar(a);print('CONTROL $mode flags=${a.redFlags}');
await t.pumpWidget(SizedBox());expect(prior,a.redFlags.length);
},()=>MockClient((r)async{
calls++;return http.Response.bytes(utf8.encode(mode=='full'?'<div class="product-description__content">mühərrik işləmir</div><div class="product-price__i--bold">19 000 ₼</div>':'<html></html>'),mode=='down'?503:200);
}));
});}
