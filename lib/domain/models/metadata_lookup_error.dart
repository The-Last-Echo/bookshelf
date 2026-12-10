import 'book_metadata.dart';

sealed class MetadataLookupError implements Exception {
  const MetadataLookupError(this.message);
  final String message;
  @override
  String toString() => message;
}

class OnlineAccessDisabled extends MetadataLookupError {
  const OnlineAccessDisabled(super.message);
}

class MetadataNetworkUnavailable extends MetadataLookupError {
  const MetadataNetworkUnavailable(super.message);
}

class MetadataRequestTimedOut extends MetadataLookupError {
  const MetadataRequestTimedOut(super.message);
}

class MetadataRateLimited extends MetadataLookupError {
  const MetadataRateLimited(super.message);
}

class MetadataServerFailure extends MetadataLookupError {
  const MetadataServerFailure(super.message, this.statusCode);
  final int statusCode;
}

class MetadataUnreadableResponse extends MetadataLookupError {
  const MetadataUnreadableResponse(super.message);
}

class MetadataResponseTooLarge extends MetadataLookupError {
  const MetadataResponseTooLarge(super.message);
}

class MetadataUnexpectedContent extends MetadataLookupError {
  const MetadataUnexpectedContent(super.message);
}

abstract interface class MetadataSource {
  MetadataSourceId get sourceId;
  Future<List<BookMetadata>> lookupByIsbn(String isbn13);
  Future<List<BookMetadata>> search(String text);
}
