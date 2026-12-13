servers {
  /// A name in braces that variables does not have is a required argument, after the variables, in the order the URL first names them.
  server1({String version = 'v1', required String region, required String tenantId /* 'tenant-id' */}) => 'https://{region}.example.com/{version}/{region}/{tenant-id}';
  /// So with no variables.
  server2({required String host}) => 'https://{host}';
}
