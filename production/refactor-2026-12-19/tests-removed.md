# Tests removed

**None removed so far.** The 28 tests below are proven duplicates, ready to remove. The command that would have taken them
out was stopped by a Claude Code safety check that asks for a person's approval, so they are all still in the suite.

Paths are under `legion/tests/`. Why each can go: the covering test makes the same checks on the same behaviour, or makes
them and more. Proof: the fault in the last column was put into a separate copy of the game; the duplicate and the
covering test both failed on it, and both pass on the real code. Card faults are in `src/core/card_scripts.gd`.

| Duplicate | Covering test that stays | Fault both caught |
|---|---|---|
| `test_automated_runs_use_the_test_file` in `unit/ui/ui_customisation_test.gd` | `test_automated_runs_save_the_back_in_the_test_file` in `unit/ui/ui_card_back_test.gd` | `Customisation.settings_path` always returns the player's file |
| `test_hypnotise_still_needs_a_free_zone_and_a_legal_target` in `unit/rules/rules_l9_hypnotise_zone_test.gd` | `test_hypnotise_cannot_be_cast_without_a_free_zone` in `unit/rules/rules_cards_test.gd` | the "No free zone on your side" check no longer runs (`match_engine.gd`) |
| `test_c037_solomon_captain_gains_ten_only_while_protecting` in `unit/cards/cards_db_update_2026_10_17_test.gd` | `test_c037_solomon_gains_10_atk_only_while_protecting_a_unit` in `unit/cards/cards_db_update_2026_11_03_test.gd` | +10 ATK becomes +9 |
| `test_marked_by_the_abyss_raises_base_ap_without_exhaust` in `unit/cards/cards_db_update_2026_11_10_test.gd` | `test_c149_still_raises_base_ap_by_one` in `unit/cards/cards_db_update_2026_12_10_test.gd` | the extra AP is gone |
| `test_c226_negates_a_cast_spell_which_goes_to_spent` in `unit/cards/cards_db_update_2026_11_24_new_test.gd` | `test_c226_spell_nullification_only_negates` in `unit/cards/cards_db_update_2026_12_03_test.gd` | the Trap no longer negates |
| `test_c164_secret_venom_pack_paralyses_debilitates_and_boosts_the_attacked_unit` in `unit/cards/cards_db_update_2026_11_17_test.gd` | `test_c164_secret_venom_pack_paralyses_and_debilitates_the_attacked_unit` in `unit/cards/cards_db_update_2026_11_24_changed_test.gd` | Paralyse becomes Curse |
| `test_c036_dante_ability_applies_8_burn` in `unit/cards/cards_db_update_2026_11_24_changed_test.gd` | `test_c036_dante_ability_applies_8_burn` in `unit/cards/cards_db_update_2026_11_18_test.gd` | 8 Burn becomes 7 |
| `test_c199_angered_komodo_gives_itself_pierce_on_summon` in `unit/cards/cards_units_test.gd` | `test_c199_angered_komodo_gains_pierce_on_summon` in `unit/cards/cards_db_update_2026_11_18_test.gd` | Pierce becomes Nimble |
| `test_c179_tyrants_lantern_applies_4_burn` in `unit/cards/cards_db_update_2026_11_18_test.gd` | `test_tyrants_lantern_burns_and_makes_the_unit_fire_this_turn` in `unit/cards/cards_db_update_2026_11_10_test.gd` | 4 Burn becomes 3 |
| `test_solomon_tyrannical_exhausts_the_unit_it_protects` in `unit/cards/cards_db_update_2026_11_10_test.gd` | `test_c181_solomon_exhausts_the_unit_it_protects_for_4_atk` in `unit/cards/cards_db_update_2026_11_18_test.gd` | +4 ATK becomes +3 |
| `test_c181_solomon_destroyed_applies_12_burn_to_your_units` in `unit/cards/cards_db_update_2026_11_24_changed_test.gd` | `test_c181_solomon_destroyed_burns_its_controllers_units` in `unit/cards/cards_db_update_2026_11_18_test.gd` | 12 Burn becomes 11 |
| `test_c054_strength_in_unity_scales_with_unique_races` in `unit/cards/cards_powers_extra_test.gd` | `test_c054_strength_in_unity_gives_atk_only` in `unit/cards/cards_db_update_2026_11_24_changed_test.gd` | x2 per Race becomes x3 |
| `test_c067_void_basilisk_applies_one_debilitate_on_summon` in `unit/cards/cards_db_update_2026_12_08_test.gd` | `test_c067_void_basilisk_applies_1_debilitate_in_its_column` in `unit/cards/cards_db_update_2026_11_24_changed_test.gd` | Debilitate becomes Paralyse |
| `test_f02_02_cancel_at_zone_choice_refunds_nothing_was_paid` in `unit/rules/rules_f02_test.gd` | `test_cancelling_summon_before_commit_refunds_nothing_and_keeps_card` in `unit/rules/rules_summon_test.gd` | cancelling a choice gives 1 AP (`effect_engine.gd`) |
| `test_text_shows_current_over_capacity` in `unit/ui/ap_display_test.gd` | `test_text_shows_current_over_capacity` in `unit/ui/ui_ap_gem_row_test.gd` | the AP text reads "AP 1 of 2" (`ap_gems.gd`) |
| `test_b4_hovering_with_nothing_selected_shows_the_hovered_card` in `integration/ui/ui_p_batch_b_test.gd` | `test_b4_hovering_a_card_with_nothing_selected_shows_it_until_the_hover_ends` in `integration/ui/ui_duel_panels_j_test.gd` | a hovered card never shows when nothing is selected (`game_details.gd`) |
| `test_b4_a_selected_card_stays_shown_while_another_is_hovered` in `integration/ui/ui_p_batch_b_test.gd` | `test_j4_clicking_a_card_shows_it_and_hovering_another_keeps_it` in `integration/ui/ui_duel_panels_j_test.gd` | a hovered card replaces the selected one (`game_details.gd`) |
| `test_c061_sanctified_blade_heals_adjacent` in `unit/cards/cards_powers_extra_test.gd` | `test_c061_sanctified_blade_on_summon_offers_8_medic_to_an_adjacent_ally` in `unit/cards/cards_db_update_2026_11_03_extra_test.gd` | 8 Medic becomes 7 |
| `test_c069_magentric_gives_adjacent_unit_one_cleanse` in `unit/cards/cards_units_test.gd` | `test_c069_magentric_on_summon_cleanse_on_an_adjacent_unit_is_optional` in `unit/cards/cards_db_update_2026_11_03_test.gd` | Cleanse becomes Pierce |
| `test_c182_shimmer_serum_atk_gain_lasts_this_turn_only` in `unit/cards/cards_db_update_2026_10_18_test.gd` | `test_c182_shimmer_serum_gives_10_atk_until_end_of_turn` in `unit/cards/cards_db_update_2026_11_03_test.gd` | +10 ATK no longer ends with the turn |
| `test_c177_illusionist_gains_30_atk_on_its_turn` in `unit/cards/cards_db_update_2026_11_03_extra_test.gd` | `test_c177_illusionist_is_typeless_and_gains_thirty_on_its_own_turn` in `unit/cards/cards_db_update_2026_10_17_test.gd` | +30 ATK becomes +29 |
| `test_c205_destruction_soul_transforms_when_the_opponent_has_30_hp_more` in `unit/cards/cards_db_update_2026_12_03_test.gd` | `test_c205_destruction_soul_transforms_only_when_30_hp_behind` in `unit/cards/cards_db_update_2026_11_18_test.gd` | 30 HP behind becomes 29 |
| `test_c021_shen_in_defence_weakens_an_opposing_summon_by_eight` in `unit/cards/cards_db_update_2026_12_07_test.gd` | `test_shen_in_defence_stance_triggers_and_weakens_the_summon` in `unit/cards/cards_shen_trigger_1211_test.gd` | -8 ATK becomes -7 |
| `test_c139_magical_council_reduces_spell_costs` in `unit/cards/cards_powers_extra_test.gd` | `test_c139_magical_council_does_not_discount_traps_or_go_below_zero` in `cards/unchanged_powers_fusions_test.gd` | the Spell discount is gone |
| `test_c141_bahatia_blocks_opponent_summoning_its_type` in `unit/cards/cards_powers_extra_test.gd` | `test_c141_bahatia_blocks_summoning_its_type_from_hand` in `unit/cards/cards_db_update_2026_12_10_test.gd` | the Summon lock is gone |
| `test_c220_on_summon_can_change_every_unit_to_earth` in `unit/rules/rules_playtest_2026_12_02_test.gd` | `test_c220_changes_every_unit_on_the_field_to_earth_permanently` in `unit/cards/cards_db_update_2026_11_24_new_test.gd` | Earth becomes Fire |
| `test_c024_chidori_monk_gains_infiltrate` in `unit/cards/cards_units_test.gd` | `test_c024_chidori_monk_infiltrate_comes_from_summon_only` in `cards/unchanged_units_test.gd` | Infiltrate becomes Nimble |
| `test_continuous_aura_reads_reversed_while_active` in `unit/rules/rules_l15_sneaky_snunday_test.gd` | `test_snunday_flips_continuous_aura_while_active_and_restores_after` in `unit/rules/rules_cards_test.gd` | a DEF change is not reversed (`game_core.gd`) |

## Looked at and kept

- `test_bot_v2_takes_lethal_through_a_guard` (`unit/ai/bot_v2_test.gd`): reads the same as a test in
  `bot_l27_decisions_test.gd`, but its board leaves the bot a Hand and AP, so it is another position.
- `test_bahatia_details_state_each_effect_once` (`unit/ui/rules_sections_2026_12_03_test.gd`) and
  `test_bahatia_still_one_once_per_turn_block` (`unit/ui/feedback_batch2_2026_12_03_test.gd`): the same test, but neither
  failed on the fault tried, so there is no proof.
- `test_records_are_stamped_with_schema_version_two` (`unit/telemetry/telemetry_collector_test.gd`): only restates a
  constant, but nothing else checks the version.
- `test_opponent_plate_keeps_no_room_for_the_hand` (`unit/ui/hud_feedback_2026_12_07_test.gd`) and
  `test_draft_pennant_draws_no_card_fan_or_offers_count` (`unit/ui/category_icons_2026_12_08_test.gd`): they only look for
  old names in the code, but they come from owner feedback and no other test covers it.
