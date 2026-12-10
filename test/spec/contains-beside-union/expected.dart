sealed class Words { // oneOf
  WordsStringList(List<String>),
  WordsIntList(List<int>),
}

typedef Tagged = Words;

typedef TaggedClosed = Words;
