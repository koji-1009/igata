/// Of the lengths two members say, those of both: here the second's.
///
/// Min items: `2`
/// Max items: `2`
class Inner(String item1, int item2);

/// And here the first's.
///
/// Min items: `2`
/// Max items: `2`
class Outer(String item1, int item2);

/// A not leaves out the lengths below its own.
///
/// Min items: `1`
/// Max items: `2`
class NotShort(String item1, int item2);

/// And those past them.
///
/// Min items: `2`
/// Max items: `4`
class NotLong(String item1, int item2);

/// Of a not that leaves out fewer lengths, its own stay.
///
/// Min items: `2`
/// Max items: `2`
class NotEmpty(String item1, int item2);

/// So of one that leaves out those past more.
///
/// Min items: `2`
/// Max items: `2`
class NotMany(String item1, int item2);
