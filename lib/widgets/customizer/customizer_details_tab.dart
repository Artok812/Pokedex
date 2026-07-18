import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/team_member.dart';
import '../../providers/team_provider.dart';
import '../../providers/pokemon_provider.dart';
import '../../services/poke_api_service.dart';
import '../../utils/nature_utils.dart';
import '../../utils/string_utils.dart';
import '../../services/fakemon_storage_service.dart';

class CustomizerDetailsTab extends StatefulWidget {
  final int slotIndex;
  final TeamMember member;
  final Color themeColor;

  const CustomizerDetailsTab({
    super.key,
    required this.slotIndex,
    required this.member,
    required this.themeColor,
  });

  @override
  State<CustomizerDetailsTab> createState() => _CustomizerDetailsTabState();
}

class _CustomizerDetailsTabState extends State<CustomizerDetailsTab> {
  List<String> _allItems = [];

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final list = await PokeApiService().fetchItemsList();
      if (mounted) {
        setState(() {
          _allItems = list.map((item) {
            final name = item['name'] as String;
            return formatGeneralName(name);
          }).toList();
        });
      }
    } catch (e) {
      // Ignore
    }
  }


  Widget _buildDescriptionRow({
    required IconData icon,
    required String title,
    required String content,
    required Color accentColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: accentColor),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Colors.white70,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                TextSpan(text: content),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = widget.member.pokemon;
    final teamProvider = context.read<TeamProvider>();
    final natureStats = NatureUtils.getStatsFromNature(widget.member.selectedNature ?? 'Hardy');
    final currentBoost = natureStats['boost']!;
    final currentNerf = natureStats['nerf']!;

    final customAbilities = FakemonStorageService.loadAllCustomAbilities().map((e) => e['name'] as String).toList();
    final abilitiesList = {...pokemon.abilities, ...customAbilities}.toList();
    String? currentAbility = widget.member.selectedAbility;
    if (currentAbility != null && !abilitiesList.contains(currentAbility)) {
      currentAbility = null;
    }
    if (currentAbility == null && abilitiesList.isNotEmpty) {
      currentAbility = abilitiesList.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          dropdownColor: const Color(0xFF1E1E2E),
          initialValue: currentAbility,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            labelText: 'Ability',
            labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white12),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: widget.themeColor),
            ),
          ),
          items: abilitiesList.map((a) {
            return DropdownMenuItem<String>(
              value: a,
              child: Text(formatGeneralName(a), overflow: TextOverflow.ellipsis),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              teamProvider.updateActiveTeamMemberAbility(widget.slotIndex, val);
            }
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                dropdownColor: const Color(0xFF1E1E2E),
                initialValue: currentBoost,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Boosted Stat (+10%)',
                  labelStyle: const TextStyle(color: Colors.grey, fontSize: 11),
                  enabledBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: widget.themeColor),
                  ),
                ),
                items: NatureUtils.natureStatOptions.entries.map((e) {
                  return DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    final newNature = NatureUtils.getNatureFromStats(val, currentNerf);
                    teamProvider.updateActiveTeamMemberNature(widget.slotIndex, newNature);
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<String>(
                dropdownColor: const Color(0xFF1E1E2E),
                initialValue: currentNerf,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Nerfed Stat (-10%)',
                  labelStyle: const TextStyle(color: Colors.grey, fontSize: 11),
                  enabledBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: widget.themeColor),
                  ),
                ),
                items: NatureUtils.natureStatOptions.entries.map((e) {
                  return DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    final newNature = NatureUtils.getNatureFromStats(currentBoost, val);
                    teamProvider.updateActiveTeamMemberNature(widget.slotIndex, newNature);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.psychology_rounded, color: widget.themeColor, size: 16),
              const SizedBox(width: 8),
              Text(
                'Resulting Nature: ',
                style: TextStyle(color: Colors.grey[400], fontSize: 13),
              ),
              Text(
                widget.member.selectedNature ?? 'Hardy',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<String>.empty();
            }
            return _allItems.where((String option) {
              return option.toLowerCase().contains(
                    textEditingValue.text.toLowerCase(),
                  );
            });
          },
          onSelected: (String selection) {
            teamProvider.updateActiveTeamMemberHeldItem(widget.slotIndex, selection);
          },
          fieldViewBuilder: (
            context,
            textEditingController,
            focusNode,
            onFieldSubmitted,
          ) {
            if (textEditingController.text != (widget.member.heldItem ?? '')) {
              textEditingController.text = widget.member.heldItem ?? '';
            }
            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Held Item',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                enabledBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white12),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: widget.themeColor),
                ),
              ),
              onChanged: (val) {
                teamProvider.updateActiveTeamMemberHeldItem(widget.slotIndex, val);
              },
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4.0,
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 250,
                  height: 200,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final String option = options.elementAt(index);
                      return ListTile(
                        title: Text(
                          option,
                          style: const TextStyle(color: Colors.white),
                        ),
                        onTap: () => onSelected(option),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              (() {
                final abilityName = widget.member.selectedAbility ?? currentAbility ?? '';
                final details = context.read<PokemonProvider>().getAbilityDetailsSync(abilityName);
                final text = details?['flavor_text'] as String? ?? 'No description available.';
                if (details == null && abilityName.isNotEmpty) {
                  context.read<PokemonProvider>().fetchAbility(abilityName);
                }
                return _buildDescriptionRow(
                  icon: Icons.star_rounded,
                  title: 'Ability',
                  content: text,
                  accentColor: widget.themeColor,
                );
              })(),
              const Divider(color: Colors.white10, height: 20),
              _buildDescriptionRow(
                icon: Icons.psychology_rounded,
                title: 'Nature',
                content: NatureUtils.getNatureDescription(widget.member.selectedNature),
                accentColor: widget.themeColor,
              ),
              const Divider(color: Colors.white10, height: 20),
              (() {
                final itemName = widget.member.heldItem;
                final clean = itemName != null && itemName.trim().isNotEmpty
                    ? itemName.trim().toLowerCase().replaceAll(' ', '-')
                    : '';
                final details = clean.isNotEmpty
                    ? context.read<PokemonProvider>().getItemDetailsSync(clean)
                    : null;
                String text = 'No item held.';
                if (clean.isNotEmpty) {
                  final desc = details?['flavor_text'] as String? ?? '';
                  text = desc.isNotEmpty && desc != 'No details available.'
                      ? desc
                      : (details?['effect'] as String? ?? 'No description available.');
                  if (details == null) {
                    PokeApiService().fetchItemDetails(clean);
                  }
                }
                return _buildDescriptionRow(
                  icon: Icons.backpack_rounded,
                  title: 'Held Item',
                  content: text,
                  accentColor: widget.themeColor,
                );
              })(),
            ],
          ),
        ),
      ],
    );
  }
}
