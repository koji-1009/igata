// HEAD /things
query headThings: HeadThingsOperation -> HeadThingsResult {
  /// exists
  200 HeadThingsResult200 {
    int? xSize; // 'x-size'
  }
  /// not modified
  304 HeadThingsResult304;
  unexpected HeadThingsResultUnexpected;
  other HeadThingsResultOther;
  future HeadThingsResultFuture;
  dataOrThrow: void;
}
