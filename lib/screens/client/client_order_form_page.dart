import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import 'client_order_dashboard_page.dart';
import 'map_picker_page.dart';

class ClientOrderFormPage extends StatefulWidget {
  const ClientOrderFormPage({super.key, required this.type});
  final String type;

  @override
  State<ClientOrderFormPage> createState() => _ClientOrderFormPageState();
}

class _ClientOrderFormPageState extends State<ClientOrderFormPage> {
  final destination = TextEditingController();
  final pickupAddress = TextEditingController();
  final note = TextEditingController();

  PickedLocation? destinationLocation;
  bool loading = false;

  bool get isDelivery => widget.type == 'livraison';

  @override
  void dispose() {
    destination.dispose();
    pickupAddress.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _pickDestination() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerPage(
          title: 'Choisir votre position de livraison',
          initialLocation: destinationLocation,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      destinationLocation = result;
      if (destination.text.trim().isEmpty) {
        destination.text = result.label;
      }
    });
  }

  Future<void> _submit() async {
    if (destinationLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indiquez votre position sur la carte.')),
      );
      return;
    }

    final pickup = pickupAddress.text.trim();
    if (isDelivery && pickup.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indiquez le lieu où le livreur doit récupérer votre colis.')),
      );
      return;
    }

    final instruction = note.text.trim();
    if (!isDelivery && instruction.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('L’instruction est obligatoire. Indiquez ce que vous souhaitez commander et toute précision utile.')),
      );
      return;
    }

    setState(() => loading = true);
    try {
      final api = context.read<AuthProvider>().api;
      final data = await api.request(
        'POST',
        '/orders',
        authenticated: true,
        body: {
          'type': widget.type,
          if (isDelivery) 'pickup_address': pickup,
          'destination_address': destination.text.trim().isEmpty
              ? destinationLocation!.label
              : destination.text.trim(),
          'destination_latitude': destinationLocation!.latitude,
          'destination_longitude': destinationLocation!.longitude,
          'note': instruction,
        },
      );
      final order = OrderModel.fromJson(
        Map<String, dynamic>.from(data['order'] as Map),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ClientOrderDashboardPage(orderId: order.id),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      var message = 'Commande impossible.';
      if (e is ApiException && e.body is Map) {
        message = Map<String, dynamic>.from(e.body as Map)['message']?.toString() ?? message;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _destinationCard() {
    final loc = destinationLocation;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.location_on, color: AppColors.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Ajouter votre position',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _pickDestination,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Ajouter votre position'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (loc != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(loc.latitude, loc.longitude),
                      initialZoom: 15,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.ma3h.ma_livraison',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(loc.latitude, loc.longitude),
                            width: 45,
                            height: 45,
                            child: const Icon(
                              Icons.location_pin,
                              color: AppColors.primary,
                              size: 42,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${loc.latitude.toStringAsFixed(6)}, ${loc.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Appuyez sur « Ajouter votre position » puis utilisez votre position GPS ou touchez la carte pour choisir votre emplacement.',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isDelivery ? 'Nouvelle livraison' : 'Course personnelle'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.primaryLight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.info_outline),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isDelivery
                          ? 'Vous avez déjà acheté ou commandé un colis ? Indiquez où le récupérer et MA Livraison vous le livre. Vous payez uniquement les frais de livraison.'
                          : 'Décrivez vos achats et indiquez où vous souhaitez être livré. Le prix des articles sera confirmé par MA Livraison.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (isDelivery) ...[
            TextField(
              controller: pickupAddress,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Lieu de récupération du colis *',
                hintText: 'Ex. : Agence DHL Parakou, boutique Jumia, marché Arzèkè…',
                helperText: 'Saisissez simplement le nom ou l’adresse du lieu. Aucune carte n’est nécessaire pour le retrait.',
                prefixIcon: Icon(Icons.store_mall_directory_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _destinationCard(),
          const SizedBox(height: 12),
          TextField(
            controller: note,
            minLines: 4,
            maxLines: 7,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: isDelivery ? 'Instructions pour le retrait (facultatif)' : 'Instruction *',
              hintText: isDelivery
                  ? 'Ex. : nom du destinataire, référence du colis, personne à contacter…'
                  : 'Ex. : description de votre commande.',
              helperText: isDelivery
                  ? 'Ajoutez toute précision qui aidera le livreur à retrouver votre colis.'
                  : 'Décrivez ce que vous souhaitez commander et toute précision utile pour le livreur.',
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 48),
                child: Icon(Icons.notes_outlined),
              ),
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            color: AppColors.primaryLight,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.payments_outlined),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Les frais de livraison sont calculés selon la distance réellement parcourue. Aucun frais fixe de service n’est ajouté.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: loading ? null : _submit,
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Envoyer ma demande'),
            ),
          ),
        ],
      ),
    );
  }
}
