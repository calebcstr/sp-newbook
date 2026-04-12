// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import '../../../../data/models/notebook_model.dart';
// import '../../../../core/constants/app_constants.dart';
// import '../bloc/notebook_bloc.dart';
// import 'notebook_editor_screen.dart';

// class NotebookListScreen extends StatelessWidget {
//   final String userId;
//   const NotebookListScreen({super.key, required this.userId});

//   @override
//   Widget build(BuildContext context) {
//     return BlocBuilder<NotebookBloc, NotebookState>(
//       builder: (context, state) {
//         return Scaffold(
//           backgroundColor: const Color(0xFFF8F9FA),
//           body: switch (state) {
//             NotebookLoading() => const Center(
//                 child: CircularProgressIndicator(color: Color(0xFF1A73E8))),
//             NotebookError(:final message) => Center(child: Text(message)),
//             NotebookLoaded(:final notebooks) => notebooks.isEmpty
//                 ? _EmptyState(userId: userId)
//                 : _NotebookGrid(notebooks: notebooks, userId: userId),
//             _ => const SizedBox(),
//           },
//           floatingActionButton: FloatingActionButton.extended(
//             onPressed: () => _showCreateDialog(context),
//             backgroundColor: const Color(0xFF1A73E8),
//             icon: const Icon(Icons.add, color: Colors.white),
//             label: const Text('New Notebook',
//                 style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
//           ),
//         );
//       },
//     );
//   }

//   void _showCreateDialog(BuildContext context) {
//     final controller = TextEditingController();
//     String selectedColor = notebookColors.first;

//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setState) => AlertDialog(
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//           title: const Text('New Notebook',
//               style: TextStyle(fontWeight: FontWeight.w700)),
//           content: Column(
//             mainAxisSize: MainAxisSize.min,
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               TextField(
//                 controller: controller,
//                 autofocus: true,
//                 decoration: InputDecoration(
//                   hintText: 'Notebook title',
//                   border: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(10)),
//                   contentPadding: const EdgeInsets.symmetric(
//                       horizontal: 12, vertical: 10),
//                 ),
//               ),
//               const SizedBox(height: 16),
//               const Text('Color',
//                   style: TextStyle(
//                       fontWeight: FontWeight.w600, color: Color(0xFF5F6368))),
//               const SizedBox(height: 8),
//               Wrap(
//                 spacing: 8,
//                 children: notebookColors.map((color) {
//                   final c = Color(int.parse(color.replaceFirst('#', '0xFF')));
//                   return GestureDetector(
//                     onTap: () => setState(() => selectedColor = color),
//                     child: Container(
//                       width: 32,
//                       height: 32,
//                       decoration: BoxDecoration(
//                         color: c,
//                         shape: BoxShape.circle,
//                         border: selectedColor == color
//                             ? Border.all(color: Colors.black, width: 2.5)
//                             : null,
//                       ),
//                     ),
//                   );
//                 }).toList(),
//               ),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(ctx),
//               child: const Text('Cancel'),
//             ),
//             ElevatedButton(
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: const Color(0xFF1A73E8),
//                 foregroundColor: Colors.white,
//                 shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(8)),
//               ),
//               onPressed: () {
//                 final title = controller.text.trim();
//                 if (title.isNotEmpty) {
//                   context.read<NotebookBloc>().add(NotebookCreateRequested(
//                         userId: userId,
//                         title: title,
//                         color: selectedColor,
//                       ));
//                   Navigator.pop(ctx);
//                 }
//               },
//               child: const Text('Create'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ── Notebook Grid ─────────────────────────────────────────────────────────────

// class _NotebookGrid extends StatelessWidget {
//   final List<NotebookModel> notebooks;
//   final String userId;

//   const _NotebookGrid({required this.notebooks, required this.userId});

//   @override
//   Widget build(BuildContext context) {
//     return GridView.builder(
//       padding: const EdgeInsets.all(16),
//       gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
//         crossAxisCount: 3,
//         crossAxisSpacing: 16,
//         mainAxisSpacing: 16,
//         childAspectRatio: 0.78,
//       ),
//       itemCount: notebooks.length,
//       itemBuilder: (context, index) =>
//           _NotebookCard(notebook: notebooks[index], userId: userId),
//     );
//   }
// }

// // ── Notebook Card ─────────────────────────────────────────────────────────────

// class _NotebookCard extends StatelessWidget {
//   final NotebookModel notebook;
//   final String userId;

//   const _NotebookCard({required this.notebook, required this.userId});

//   Color get _color =>
//       Color(int.parse(notebook.color.replaceFirst('#', '0xFF')));

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: () => Navigator.push(
//         context,
//         MaterialPageRoute(
//           builder: (_) => NotebookEditorScreen(notebook: notebook),
//         ),
//       ),
//       onLongPress: () => _showOptions(context),
//       child: Container(
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(14),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.06),
//               blurRadius: 8,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             // Color header
//             Container(
//               height: 90,
//               decoration: BoxDecoration(
//                 color: _color,
//                 borderRadius:
//                     const BorderRadius.vertical(top: Radius.circular(14)),
//               ),
//               child: Center(
//                 child: Icon(Icons.menu_book_rounded,
//                     color: Colors.white.withOpacity(0.8), size: 36),
//               ),
//             ),
//             Padding(
//               padding: const EdgeInsets.all(10),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     notebook.title,
//                     style: const TextStyle(
//                       fontWeight: FontWeight.w600,
//                       fontSize: 14,
//                       color: Color(0xFF202124),
//                     ),
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                   const SizedBox(height: 4),
//                   Text(
//                     '${notebook.pageCount} page${notebook.pageCount == 1 ? '' : 's'}',
//                     style: const TextStyle(
//                       fontSize: 11,
//                       color: Color(0xFF80868B),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   void _showOptions(BuildContext context) {
//     showModalBottomSheet(
//       context: context,
//       shape: const RoundedRectangleBorder(
//         borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
//       ),
//       builder: (ctx) => SafeArea(
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             const SizedBox(height: 8),
//             Container(
//               width: 40,
//               height: 4,
//               decoration: BoxDecoration(
//                 color: Colors.grey.shade300,
//                 borderRadius: BorderRadius.circular(2),
//               ),
//             ),
//             const SizedBox(height: 12),
//             _OptionTile(
//               icon: Icons.drive_file_rename_outline,
//               label: 'Rename',
//               onTap: () {
//                 Navigator.pop(ctx);
//                 _showRenameDialog(context);
//               },
//             ),
//             _OptionTile(
//               icon: Icons.copy_rounded,
//               label: 'Duplicate',
//               onTap: () {
//                 context
//                     .read<NotebookBloc>()
//                     .add(NotebookDuplicateRequested(notebook));
//                 Navigator.pop(ctx);
//               },
//             ),
//             _OptionTile(
//               icon: Icons.delete_outline_rounded,
//               label: 'Delete',
//               color: Colors.red,
//               onTap: () {
//                 context
//                     .read<NotebookBloc>()
//                     .add(NotebookDeleteRequested(notebook.id));
//                 Navigator.pop(ctx);
//               },
//             ),
//             const SizedBox(height: 8),
//           ],
//         ),
//       ),
//     );
//   }

//   void _showRenameDialog(BuildContext context) {
//     final controller = TextEditingController(text: notebook.title);
//     showDialog(
//       context: context,
//       builder: (ctx) => AlertDialog(
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//         title: const Text('Rename Notebook',
//             style: TextStyle(fontWeight: FontWeight.w700)),
//         content: TextField(
//           controller: controller,
//           autofocus: true,
//           decoration: InputDecoration(
//             border:
//                 OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
//             contentPadding:
//                 const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//           ),
//         ),
//         actions: [
//           TextButton(
//               onPressed: () => Navigator.pop(ctx),
//               child: const Text('Cancel')),
//           ElevatedButton(
//             style: ElevatedButton.styleFrom(
//               backgroundColor: const Color(0xFF1A73E8),
//               foregroundColor: Colors.white,
//               shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(8)),
//             ),
//             onPressed: () {
//               final title = controller.text.trim();
//               if (title.isNotEmpty) {
//                 context.read<NotebookBloc>().add(NotebookRenameRequested(
//                       notebookId: notebook.id,
//                       newTitle: title,
//                     ));
//                 Navigator.pop(ctx);
//               }
//             },
//             child: const Text('Save'),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ── Option Tile ───────────────────────────────────────────────────────────────

// class _OptionTile extends StatelessWidget {
//   final IconData icon;
//   final String label;
//   final VoidCallback onTap;
//   final Color color;

//   const _OptionTile({
//     required this.icon,
//     required this.label,
//     required this.onTap,
//     this.color = const Color(0xFF202124),
//   });

//   @override
//   Widget build(BuildContext context) {
//     return ListTile(
//       leading: Icon(icon, color: color),
//       title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
//       onTap: onTap,
//     );
//   }
// }

// // ── Empty State ───────────────────────────────────────────────────────────────

// class _EmptyState extends StatelessWidget {
//   final String userId;
//   const _EmptyState({required this.userId});

//   @override
//   Widget build(BuildContext context) {
//     return Center(
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           Icon(Icons.menu_book_rounded,
//               size: 72, color: Colors.grey.shade300),
//           const SizedBox(height: 16),
//           const Text(
//             'No notebooks yet',
//             style: TextStyle(
//               fontSize: 18,
//               fontWeight: FontWeight.w600,
//               color: Color(0xFF5F6368),
//             ),
//           ),
//           const SizedBox(height: 8),
//           const Text(
//             'Tap + to create your first notebook',
//             style: TextStyle(color: Color(0xFF80868B)),
//           ),
//         ],
//       ),
//     );
//   }
// }
