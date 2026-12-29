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
import 'package:telefon_flip/sources.dart';
import 'package:telefon_flip/screens/detail_screen.dart';
import 'package:telefon_flip/product_search.dart';
import 'package:telefon_flip/bid.dart';
const model='iPhone 15 Pro 256 GB';
Map row(int i,int p,[String title=model])=>{'title':title,'id':i,'legacyResourceId':i,'price':p,'path':'/elanlar/$i','description':'ideal'};
http.Response response(Object x,[int code=200])=>http.Response.bytes(utf8.encode(x is String?x:jsonEncode(x)),code);
http.Response tap(List items)=>response({'data':{'adSearch':{'ads':{'nodes':items}}}});
String html(String id,[String body='ideal'])=>'<script id="__NEXT_DATA__" type="application/json">'+jsonEncode({'props':{'pageProps':{'apolloState':{'Ad:$id':{'__typename':'Ad','id':id,'legacyResourceId':id,'body':body,'path':'/elanlar/$id'}}}}})+'</script>';
final it=catalog.firstWhere((e)=>e.name=='iPhone 15 Pro 256GB');
final b=BidStore.instance;
List<Map> sample(int base)=>[for(int i=1;i<=6;i++)row(i,base+i*100)];
Future<T> using<T>(int base,Future<T> Function() task,{Completer<void>? gate,Completer<void>? entered})=>http.runWithClient(task,()=>MockClient((r)async{
if(r.method=='POST')return tap([]);
if(!r.url.queryParameters.containsKey('q')||r.url.queryParameters['q']==it.query){
if(entered!=null&&!entered.isCompleted)entered.complete();if(gate!=null)await gate.future;
return response({'items':r.url.queryParameters['page']=='1'?sample(base):[]});}
return response({'items':[]});}));
void main(){test('race 160',()async{
const mode=160;SharedPreferences.setMockInitialValues({});await b.load();final wait=Completer<void>(),ready=Completer<void>();
Future<void> run(bool all)async{if(all){await b.refreshAll();}else{await b.refreshOne(it);}}
final slow=using(800,()=>run(mode==157||mode==160),gate:wait,entered:ready);
await ready.future.timeout(Duration(seconds:4));await using(1200,()=>run(mode==158||mode==160));
print('RACE $mode fast=${b.prices[it.id]?.median}');wait.complete();await slow;
final p=await SharedPreferences.getInstance();final saved=jsonDecode(p.getString('bid_prices_v1')!)[it.id]['m'];
print('RACE $mode final=${b.prices[it.id]?.median} saved=$saved history=${b.history[it.id]}');
expect(saved,1550,reason:'The more recent request should win');});}
