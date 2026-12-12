// GET /r
query getR: GetROperation -> GetRResult {
  unexpected GetRResultUnexpected;
  other GetRResultOther;
  dataOrThrow: Never;
}

// PUT /r
mutation putR: PutROperation -> PutRResult {
  unexpected PutRResultUnexpected;
  other PutRResultOther;
  dataOrThrow: Never;
}

// POST /r
mutation postR: PostROperation -> PostRResult {
  unexpected PostRResultUnexpected;
  other PostRResultOther;
  dataOrThrow: Never;
}

// DELETE /r
mutation deleteR: DeleteROperation -> DeleteRResult {
  unexpected DeleteRResultUnexpected;
  other DeleteRResultOther;
  dataOrThrow: Never;
}

// OPTIONS /r
query optionsR: OptionsROperation -> OptionsRResult {
  unexpected OptionsRResultUnexpected;
  other OptionsRResultOther;
  dataOrThrow: Never;
}

// HEAD /r
query headR: HeadROperation -> HeadRResult {
  unexpected HeadRResultUnexpected;
  other HeadRResultOther;
  dataOrThrow: Never;
}

// PATCH /r
mutation patchR: PatchROperation -> PatchRResult {
  unexpected PatchRResultUnexpected;
  other PatchRResultOther;
  dataOrThrow: Never;
}

// TRACE /r
query traceR: TraceROperation -> TraceRResult {
  unexpected TraceRResultUnexpected;
  other TraceRResultOther;
  dataOrThrow: Never;
}
