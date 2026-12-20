import 'vault_file.dart';

enum VaultViewMode { grid, list }

enum VaultGridSize { small, medium, large }

enum VaultSortBy { name, date, size, type }

enum VaultFileTypeFilter { all, photos, videos, pdfs, text, other }

extension VaultViewModeLabel on VaultViewMode {
  String get label => switch (this) {
        VaultViewMode.grid => 'Grid',
        VaultViewMode.list => 'List',
      };
}

extension VaultGridSizeLabel on VaultGridSize {
  String get label => switch (this) {
        VaultGridSize.small => 'Small',
        VaultGridSize.medium => 'Medium',
        VaultGridSize.large => 'Large',
      };
}

extension VaultSortByLabel on VaultSortBy {
  String get label => switch (this) {
        VaultSortBy.name => 'Name',
        VaultSortBy.date => 'Date added',
        VaultSortBy.size => 'File size',
        VaultSortBy.type => 'File type',
      };

  String ascendingLabel(bool ascending) => switch (this) {
        VaultSortBy.name => ascending ? 'A–Z' : 'Z–A',
        VaultSortBy.date => ascending ? 'Oldest first' : 'Newest first',
        VaultSortBy.size => ascending ? 'Smallest first' : 'Largest first',
        VaultSortBy.type => ascending ? 'Type order' : 'Reverse type order',
      };
}

extension VaultFileTypeFilterLabel on VaultFileTypeFilter {
  String get label => switch (this) {
        VaultFileTypeFilter.all => 'All',
        VaultFileTypeFilter.photos => 'Photos',
        VaultFileTypeFilter.videos => 'Videos',
        VaultFileTypeFilter.pdfs => 'PDFs',
        VaultFileTypeFilter.text => 'Text',
        VaultFileTypeFilter.other => 'Other',
      };
}

extension VaultFileTypeLabel on VaultFileType {
  String get label => switch (this) {
        VaultFileType.image => 'Photo',
        VaultFileType.video => 'Video',
        VaultFileType.pdf => 'PDF',
        VaultFileType.text => 'Text',
        VaultFileType.other => 'File',
      };
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String formatFileDate(DateTime date) {
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

String formatFileBadge(VaultFile file) {
  return switch (file.type) {
    VaultFileType.image => 'PHOTO',
    VaultFileType.video => file.duration == null
        ? 'VIDEO'
        : 'VIDEO ${_formatDuration(file.duration!)}',
    VaultFileType.pdf => file.pageCount == null
        ? 'PDF'
        : 'PDF ${file.pageCount}p',
    VaultFileType.text => 'TXT',
    VaultFileType.other => 'FILE',
  };
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

bool matchesVaultFileTypeFilter(VaultFile file, VaultFileTypeFilter filter) {
  return switch (filter) {
    VaultFileTypeFilter.all => true,
    VaultFileTypeFilter.photos => file.type == VaultFileType.image,
    VaultFileTypeFilter.videos => file.type == VaultFileType.video,
    VaultFileTypeFilter.pdfs => file.type == VaultFileType.pdf,
    VaultFileTypeFilter.text => file.type == VaultFileType.text,
    VaultFileTypeFilter.other => file.type == VaultFileType.other,
  };
}

int _typeRank(VaultFileType type) => switch (type) {
      VaultFileType.image => 0,
      VaultFileType.video => 1,
      VaultFileType.pdf => 2,
      VaultFileType.text => 3,
      VaultFileType.other => 4,
    };

List<VaultFile> sortVaultFiles(
  List<VaultFile> files,
  VaultSortBy sortBy,
  bool ascending,
) {
  final sorted = List<VaultFile>.from(files);
  sorted.sort((a, b) {
    final primary = switch (sortBy) {
      VaultSortBy.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      VaultSortBy.date => a.createdAt.compareTo(b.createdAt),
      VaultSortBy.size => a.size.compareTo(b.size),
      VaultSortBy.type => _typeRank(a.type).compareTo(_typeRank(b.type)),
    };
    final result = ascending ? primary : -primary;
    if (result != 0) return result;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return sorted;
}
