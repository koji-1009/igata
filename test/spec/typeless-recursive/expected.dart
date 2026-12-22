/// A list without type of the schema it is in: a list of its class, or a value of another kind.
class Category {
  required String name;
  IgataOmittable<CategoryChildren?> children;
}

sealed class CategoryChildren { // oneOf
  CategoryChildrenMap(Map<String, Object?>),
  CategoryChildrenCategoryList(List<Category>),
  CategoryChildrenString(String),
  CategoryChildrenNum(num),
  CategoryChildrenBool(bool),
}

/// The schema without type too.
sealed class Comment { // oneOf, or null
  CommentObject1,
  CommentList(List<Object?>),
  CommentString(String),
  CommentNum(num),
  CommentBool(bool),
}

class CommentObject1 implements Comment {
  String? text;
  IgataOmittable<CommentObject1Replies?> replies;
}

sealed class CommentObject1Replies { // oneOf
  CommentObject1RepliesMap(Map<String, Object?>),
  CommentObject1RepliesCommentList(List<Comment?>),
  CommentObject1RepliesString(String),
  CommentObject1RepliesNum(num),
  CommentObject1RepliesBool(bool),
}

/// A map without type of schemas that have one of it.
class Page {
  IgataOmittable<PageSections?> sections;
}

sealed class PageSections { // oneOf
  PageSectionsSectionMap(Map<String, Section>),
  PageSectionsList(List<Object?>),
  PageSectionsString(String),
  PageSectionsNum(num),
  PageSectionsBool(bool),
}

class Section {
  IgataOmittable<SectionPages?> pages;
}

sealed class SectionPages { // oneOf
  SectionPagesPageMap(Map<String, Page>),
  SectionPagesList(List<Object?>),
  SectionPagesString(String),
  SectionPagesNum(num),
  SectionPagesBool(bool),
}

/// A map without type of itself says nothing of any value.
typedef Folders = Object?;
