import 'package:flutter/material.dart';

// --- Firestore Collections ---
const String usersCollection = 'users';
const String notebooksCollection = 'notebooks';
const String documentsCollection = 'documents';
const String pagesCollection = 'pages';

// --- Auto-save delay ---
const Duration autoSaveDuration = Duration(seconds: 2);

// --- Default notebook colors ---
const List<String> notebookColors = [
  '#4A90D9', '#E74C3C', '#2ECC71', '#F39C12',
  '#9B59B6', '#1ABC9C', '#E67E22', '#34495E',
];

// --- Supported file types ---
const List<String> allowedFileExtensions = ['pdf'];