/// A simple command-line based RSS feed reader.
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

abstract class RssCommand extends Command<void> {
  String get feedsName =>
      globalResults!['feeds'] as String? ?? 'example/feeds.xml';

  File get feedsFile => File(feedsName);

  Future<XmlDocument> readFeeds() async {
    try {
      final input = await feedsFile.readAsString();
      return XmlDocument.parse(input);
    } catch (exception) {
      stdout.writeln('Unable to read "$feedsName" due to $exception');
      exit(1);
    }
  }

  Future<void> writeFeeds(XmlDocument document) =>
      feedsFile.writeAsString(document.toXmlString(pretty: true));
}

class AddCommand extends RssCommand {
  @override
  String get name => 'add';

  @override
  String get description => 'Adds a feed URL.';

  @override
  Future<void> run() async {
    final document = await readFeeds();
    for (final feed in argResults!.rest) {
      final builder = XmlNodeBuilder()..element('url', nest: feed);
      document.rootElement.children.add(builder.buildFragment());
    }
    await writeFeeds(document);
  }
}

class RemoveCommand extends RssCommand {
  @override
  String get name => 'rm';

  @override
  String get description => 'Removes a feed URL.';

  @override
  Future<void> run() async {
    final urls = {...argResults!.rest};
    final document = await readFeeds();
    for (final element in document.findAllElements('url').toList()) {
      if (urls.contains(element.innerText.trim())) {
        element.remove();
      }
    }
    await writeFeeds(document);
  }
}

class ListCommand extends RssCommand {
  @override
  String get name => 'list';

  @override
  String get description => 'Lists the feed URLs.';

  @override
  Future<void> run() async {
    final document = await readFeeds();
    for (final element in document.findAllElements('url')) {
      stdout.writeln(element.innerText.trim());
    }
  }
}

class ReadCommand extends RssCommand {
  @override
  String get name => 'read';

  @override
  String get description => 'Reads the feeds.';

  @override
  Future<void> run() async {
    final feeds = await readFeeds();
    final documents = feeds
        .findAllElements('url')
        .map((element) => _get(Uri.parse(element.innerText.trim())));
    try {
      await for (final document in Stream.fromFutures(documents)) {
        for (final item in document.findAllElements('item')) {
          final title = item.findElements('title').firstOrNull?.innerText;
          final link = item.findElements('link').firstOrNull?.innerText;
          if (title != null && link != null) {
            stdout.writeln('$title ($link)');
          }
        }
      }
    } catch (error) {
      stderr.writeln(error);
    } finally {
      _httpClient.close();
    }
  }

  final _httpClient = HttpClient();

  Future<XmlDocument> _get(Uri uri) async {
    final request = await _httpClient.getUrl(uri);
    final response = await request.close();
    final input = await response.decodeXmlStream().join();
    return XmlDocument.parse(input);
  }
}

final _runner = CommandRunner<void>('feeds', 'Manages and reads RSS feeds.')
  ..addCommand(AddCommand())
  ..addCommand(RemoveCommand())
  ..addCommand(ListCommand())
  ..addCommand(ReadCommand());

Future<void> main(List<String> arguments) async {
  _runner.argParser.addOption('feeds', help: 'path to current feeds');
  try {
    await _runner.run(arguments);
  } on UsageException catch (error) {
    stdout.writeln(error);
    exit(1);
  }
}
