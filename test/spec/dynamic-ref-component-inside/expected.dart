class Page {
  Meta? meta;
}

class Meta {
  String? first;
}

/// Its meta reaches this resource's item, so it is not the component Meta, which is Page's.
class Counts {
  CountsMeta? meta;
}

class CountsMeta {
  int? first;
}
