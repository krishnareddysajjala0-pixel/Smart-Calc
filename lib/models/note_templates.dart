class NoteTemplate {
  final String id;
  final String title;
  final String category;
  final String description;
  final String content;

  const NoteTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.content,
  });
}

const List<NoteTemplate> kBuiltInNoteTemplates = [
  NoteTemplate(
    id: 'grocery',
    title: 'Grocery & Shopping List',
    category: 'Daily',
    description: 'Items with quantity × rate and live total',
    content: '''Grocery Shopping
Rice 5kg: 65 * 5
Cooking Oil 2L: 145 * 2
Sugar 2kg: 48 * 2
Vegetables & Fruits: 320
Subtotal''',
  ),
  NoteTemplate(
    id: 'gst_bill',
    title: 'Shop Bill with 18% GST',
    category: 'Business',
    description: 'Line items, @ subtotal & automatic 18% GST payable',
    content: '''Customer Bill // Store Receipt
@ Item A (Qty 2): 450 * 2
@ Item B (Qty 3): 180 * 3
@ Item C (Qty 1): 260
@ Subtotal: \$2 + \$3 + \$4
Payable with 18% GST: \$5 + 18%''',
  ),
  NoteTemplate(
    id: 'monthly_budget',
    title: 'Monthly Budget & Expenses',
    category: 'Finance',
    description: 'Rent, groceries, utilities & monthly total',
    content: '''Monthly Expense Tracker
Rent & Maintenance: 12000 + 1500
Groceries & Milk: 6500
Electricity + WiFi: 1850 + 799
Fuel & Commute: 3200
Family & Misc: 2500
Subtotal''',
  ),
  NoteTemplate(
    id: 'trip_split',
    title: 'Trip Expense Split',
    category: 'Group',
    description: 'Total group spend and per-person split',
    content: '''Trip Expense Split (4 Friends)
Hotel Stay (2 Nights): 4200 * 2
Car Fuel & Toll: 2800 + 450
Food & Snacks: 3600 + 950
Subtotal
@ Per Person Share: \$5 / 4''',
  ),
  NoteTemplate(
    id: 'converter_quick',
    title: 'Unit & Currency Sheet',
    category: 'Tools',
    description: 'Distance, temperature, currency & percentage examples',
    content: '''Quick Unit & Currency Sheet
@ Distance: 12.5 km to m
@ Temperature: 98.6 degF to degC
@ Currency: 100 USD to INR
@ Interest (10% of 50000): 50000 * 10%''',
  ),
];
