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

import 'package:telefon_flip/screens/compare_screen.dart';
import 'package:telefon_flip/recent.dart';
import 'package:telefon_flip/analysis.dart';
import 'package:telefon_flip/search_service.dart';
void main(){
Map<String,dynamic> entry(int i,int p,{String text='',String suffix='',String storage='256 GB',int? hours,bool shop=false})=>{'id':i,'title':'iPhone 15 Pro $storage$suffix','price':p,'description':text,if(hours!=null)'created_time':DateTime.now().subtract(Duration(hours:hours)).millisecondsSinceEpoch~/1000,'user':{'pro':shop}};
final base=[for(int i=1;i<=6;i++)entry(i,900+i*100,hours:2)];
Future<SearchResult> run(String label,List rows,{SearchFilters? f,int pages=1,int? fail})async{
final filter=f??SearchFilters();filter.sources={Source.lalafo};var calls=0;
return await http.runWithClient(()async{final r=await SearchService.run(filter,pages:pages);
print('FLOW $label calls=$calls scanned=${r.scanned} ids=${r.items.map((e)=>e.id).toList()} median=${r.items.isEmpty?null:r.items.first.median} errors=${r.errors} kw=${filter.keywords}');return r;},
()=>MockClient((req)async{calls++;return http.Response.bytes(utf8.encode(jsonEncode({'items':rows})),fail==calls?503:200);}));}

test('111 two cases must not hide a deal',()async{
final clean=await run('control',base);
final mixed=await run('mixed',[...base,entry(41,160,suffix:' çexol'),entry(42,160,suffix:' çexol')]);
expect(clean.items.single.id,'1');expect(mixed.items.map((e)=>e.id),contains('1'));});
test('112 explicit denial is not a broken screen',()async{
final r=await run('denial',[...base,entry(43,1000,text:'Ekranda çat yoxdur',hours:1)]);
expect(r.items.map((e)=>e.id),contains('43'));});
test('113 water damage',()async{
final r=await run('water',[...base,entry(44,1000,text:'Suya düşüb',hours:1)]);
expect(r.items.map((e)=>e.id),isNot(contains('44')));});
test('114 alternate memory unit',()async{
final r=await run('storage',[...base,entry(45,1000,storage:'256 ГБ',hours:1)],f:SearchFilters(storages:{'256GB'},minDiscount:0));
expect(r.items.map((e)=>e.id),contains('45'));});
test('115 controls',()async{
for(final suffix in [' qabı',' adapter',' kabel']){final r=await run(suffix,[...base,entry(41,160,suffix:suffix),entry(42,160,suffix:suffix)]);expect(r.items.single.id,'1');expect(r.items.single.median,1250);}
final r=await run('shops',[...base,for(int i=0;i<7;i++)entry(i+40,160,shop:true)]);expect(r.items.single.median,1250);
});}
