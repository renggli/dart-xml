/// XML XPath evaluator.
library;

import 'dart:io';

import 'package:args/args.dart' as args;
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

final args.ArgParser _argumentParser = args.ArgParser()
  ..addOption('xpath', abbr: 'x', help: 'XPath expression to evaluate.')
  ..addFlag(
    'pretty',
    abbr: 'p',
    help: 'Pretty print matching XML node results.',
  )
  ..addFlag(
    'help',
    abbr: 'h',
    negatable: false,
    help: 'Display this help message.',
  );

Never _printUsage([int exitCode = 1]) {
  stdout.writeln('Usage: xml_xpath [options] -x <expression> [files]');
  stdout.writeln('       xml_xpath [options] <expression> [files]');
  stdout.writeln();
  stdout.writeln(_argumentParser.usage);
  exit(exitCode);
}

void _printSequence(XPathSequence sequence, {required bool pretty}) {
  for (final item in sequence) {
    switch (item) {
      case XPathNode(node: XmlText(:final value)):
        stdout.writeln(value);
      case XPathNode(:final node):
        stdout.writeln(node.toXmlString(pretty: pretty));
      case XPathFunctionItem():
        stdout.writeln(item);
      case _:
        stdout.writeln(item.stringValue);
    }
  }
}

void main(List<String> arguments) {
  final args.ArgResults results;
  try {
    results = _argumentParser.parse(arguments);
  } on args.ArgParserException catch (error) {
    stderr.writeln(error.message);
    _printUsage();
  }

  if (results['help'] as bool) {
    _printUsage(0);
  }

  var expression = results['xpath'] as String?;
  final rest = results.rest.toList();

  if (expression == null) {
    if (rest.isEmpty) {
      _printUsage();
    }
    expression = rest.removeAt(0);
  }

  final files = <File>[];
  for (final argument in rest) {
    final file = File(argument);
    if (file.existsSync()) {
      files.add(file);
    } else {
      stderr.writeln('File not found: $file');
      exit(2);
    }
  }

  final pretty = results['pretty'] as bool;

  if (files.isEmpty) {
    try {
      final sequence = XPathConfiguration.standard().context().evaluate(
        expression,
      );
      _printSequence(sequence, pretty: pretty);
    } on XmlException catch (exception) {
      stderr.writeln('XPath error: ${exception.message}');
      exit(4);
    }
    return;
  }

  for (final file in files) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(file.readAsStringSync());
    } on XmlException catch (exception) {
      stderr.writeln('XML error in $file: ${exception.message}');
      exit(3);
    }

    try {
      final sequence = document.xpathEvaluate(expression);
      _printSequence(sequence, pretty: pretty);
    } on XmlException catch (exception) {
      stderr.writeln('XPath error: ${exception.message}');
      exit(4);
    }
  }
}
