import '../evaluation/context.dart';
import '../evaluation/expression.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';

typedef XPathBinding = ({String name, XPathExpression expression});

class ForExpression implements XPathExpression {
  const new(this.bindings, this.body);

  final List<XPathBinding> bindings;
  final XPathExpression body;

  @override
  XPathSequence call(XPathContext context) {
    Iterable<XPathItem> loop(int index, XPathContext currentContext) sync* {
      if (index < bindings.length) {
        final binding = bindings[index];
        final sequence = binding.expression(currentContext);
        for (final item in sequence) {
          final nextContext = currentContext.copy(
            variables: {binding.name: XPathSequence.single(item)},
          );
          yield* loop(index + 1, nextContext);
        }
      } else {
        yield* body(currentContext);
      }
    }

    return XPathSequence(loop(0, context));
  }
}

class LetExpression implements XPathExpression {
  const new(this.bindings, this.body);

  final List<XPathBinding> bindings;
  final XPathExpression body;

  @override
  XPathSequence call(XPathContext context) {
    var inner = context;
    for (final binding in bindings) {
      inner = inner.copy(variables: {binding.name: binding.expression(inner)});
    }
    return body(inner);
  }
}

abstract class _QuantifiedExpression implements XPathExpression {
  const new(this.bindings, this.body, {required this.shortCircuit});

  final List<XPathBinding> bindings;
  final XPathExpression body;
  final bool shortCircuit;

  @override
  XPathSequence call(XPathContext context) {
    bool loop(int index, XPathContext currentContext) {
      if (index < bindings.length) {
        final binding = bindings[index];
        final sequence = binding.expression(currentContext);
        for (final item in sequence) {
          final nextContext = currentContext.copy(
            variables: {binding.name: XPathSequence.single(item)},
          );
          if (loop(index + 1, nextContext) == shortCircuit) {
            return shortCircuit;
          }
        }
        return !shortCircuit;
      } else {
        return body(currentContext).effectiveBooleanValue;
      }
    }

    return loop(0, context)
        ? XPathSequence.trueSequence
        : XPathSequence.falseSequence;
  }
}

class SomeExpression extends _QuantifiedExpression {
  const new(super.bindings, super.body) : super(shortCircuit: true);
}

class EveryExpression extends _QuantifiedExpression {
  const new(super.bindings, super.body) : super(shortCircuit: false);
}

class IfExpression implements XPathExpression {
  const new(this.condition, this.trueExpression, this.falseExpression);

  final XPathExpression condition;
  final XPathExpression trueExpression;
  final XPathExpression falseExpression;

  @override
  XPathSequence call(XPathContext context) =>
      condition(context).effectiveBooleanValue
      ? trueExpression(context)
      : falseExpression(context);
}
