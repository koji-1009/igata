// GET /r
query getR: GetROperation -> GetRResult {
  unexpected GetRResultUnexpected;
  other GetRResultOther;
  future GetRResultFuture;
  dataOrThrow: Never;
}

// PUT /r
mutation putR: PutROperation -> PutRResult {
  unexpected PutRResultUnexpected;
  other PutRResultOther;
  future PutRResultFuture;
  dataOrThrow: Never;
}

// POST /r
mutation postR: PostROperation -> PostRResult {
  unexpected PostRResultUnexpected;
  other PostRResultOther;
  future PostRResultFuture;
  dataOrThrow: Never;
}

// DELETE /r
mutation deleteR: DeleteROperation -> DeleteRResult {
  unexpected DeleteRResultUnexpected;
  other DeleteRResultOther;
  future DeleteRResultFuture;
  dataOrThrow: Never;
}

// OPTIONS /r
query optionsR: OptionsROperation -> OptionsRResult {
  unexpected OptionsRResultUnexpected;
  other OptionsRResultOther;
  future OptionsRResultFuture;
  dataOrThrow: Never;
}

// HEAD /r
query headR: HeadROperation -> HeadRResult {
  unexpected HeadRResultUnexpected;
  other HeadRResultOther;
  future HeadRResultFuture;
  dataOrThrow: Never;
}

// PATCH /r
mutation patchR: PatchROperation -> PatchRResult {
  unexpected PatchRResultUnexpected;
  other PatchRResultOther;
  future PatchRResultFuture;
  dataOrThrow: Never;
}

// TRACE /r
query traceR: TraceROperation -> TraceRResult {
  unexpected TraceRResultUnexpected;
  other TraceRResultOther;
  future TraceRResultFuture;
  dataOrThrow: Never;
}
