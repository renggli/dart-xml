/// Prints currency exchange table using www.floatrates.com.
library;

import 'dart:io';

import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

final HttpClient _httpClient = HttpClient();

void _writeCell([Object? output]) {
  final contents = output?.toString() ?? '';
  stdout.write(contents.padLeft(14, ' '));
  stdout.write('  ');
}

Future<void> main(List<String> arguments) async {
  if (arguments.isEmpty ||
      arguments.contains('-h') ||
      arguments.contains('--help')) {
    stdout.writeln('Usage: currencies <currency> <currency> ...');
    stdout.writeln('Example: currencies EUR CHF ...');
    exit(arguments.isEmpty ? 1 : 0);
  }
  final currencies = arguments
      .map((argument) => argument.trim().toLowerCase())
      .toSet();
  _writeCell();
  currencies.forEach(_writeCell);
  stdout.writeln();
  try {
    for (final sourceCurrency in currencies) {
      final url = 'https://www.floatrates.com/daily/$sourceCurrency.xml';
      final request = await _httpClient.getUrl(Uri.parse(url));
      final response = await request.close();
      final stream = response.decodeXmlStream();
      final contents = await stream.join();
      final document = XmlDocument.parse(contents);
      _writeCell(sourceCurrency);
      for (final targetCurrency in currencies) {
        if (sourceCurrency == targetCurrency) {
          _writeCell();
        } else {
          _writeCell(
            document.rootElement
                .findElements('item')
                .where(
                  (item) => item
                      .findElements('targetCurrency')
                      .any(
                        (element) =>
                            element.innerText.toLowerCase() == targetCurrency,
                      ),
                )
                .first
                .findElements('exchangeRate')
                .first
                .innerText,
          );
        }
      }
      stdout.writeln();
    }
  } finally {
    _httpClient.close();
  }
}
