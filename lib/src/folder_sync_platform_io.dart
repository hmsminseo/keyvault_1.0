import 'dart:io';

bool? debugFolderSyncAndroid;

bool get folderSyncIsAndroid => debugFolderSyncAndroid ?? Platform.isAndroid;
