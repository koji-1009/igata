class Question {
  String? text;
  Answer? next;
}

class Answer {
  int? score;
  Question? next;
}

/// The next of both is both, met in the other order: one type.
class Exchange {
  String? text;
  ExchangeNext? next;
  int? score;
}

class ExchangeNext {
  int? score;
  ExchangeNext? next;
  String? text;
}
