using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using BepInEx;
using BepInEx.Bootstrap;
using BepInEx.Configuration;
using BepInEx.Logging;
using HarmonyLib;

namespace SinglesSlingerConsignmentBridge;

/// <summary>
/// Stops SinglesSlinger from auto-filling tables that are not singles-sale tables
/// (by default, Consignment's tables).
///
/// SinglesSlinger fills every empty slot on every shelf in ShelfManager.m_CardShelfList,
/// and only skips vintage tables. Consignment tables are cloned vanilla CardShelf objects
/// with a custom EObjectType, so they land in that list.
///
/// SinglesSlinger reads the list exactly once, on the first step of its placement coroutines.
/// This bridge wraps those coroutines. During that first step only, it swaps in a filtered
/// copy of the list, then puts the real list back. The rest of the game never sees the swap.
/// </summary>
[BepInPlugin(Guid, Name, Version)]
[BepInDependency(SinglesSlingerGuid, BepInDependency.DependencyFlags.SoftDependency)]
[BepInDependency(ConsignmentGuid, BepInDependency.DependencyFlags.SoftDependency)]
public class Plugin : BaseUnityPlugin
{
    public const string Guid = "bridge.singlesslinger.consignment";
    public const string Name = "SinglesSlinger Consignment Bridge";
    public const string Version = "1.0.0";

    private const string SinglesSlingerGuid = "com.kritterbizkit.singlesslinger";
    private const string ConsignmentGuid = "dru.tcgshop.consignment";

    // Consignment 1.0: private const EObjectType TableType = (EObjectType)1792627021;
    private const int ConsignmentTableType = 1792627021;
    // Consignment 1.0 adds this component to every table it builds.
    private const string ConsignmentMarkerComponent = "ConsignmentStandSettings";

    private static readonly string[] PlacementCoroutines =
    {
        "SinglesSlinger.PatchIt:SetCardsOnShelfPerFrame",
        "SinglesSlinger.PatchIt:SetGradedCardsOnShelfPerFrame",
    };

    internal static ManualLogSource Log;
    private static ConfigEntry<bool> _enabled;
    private static ConfigEntry<string> _excludedTypesRaw;
    private static ConfigEntry<bool> _debug;
    private static HashSet<int> _excludedTypes = new HashSet<int>();

    private Harmony _harmony;

    private void Awake()
    {
        Log = Logger;

        _enabled = Config.Bind("General", "Enabled", true,
            "Keep SinglesSlinger from placing cards on excluded tables.");
        _excludedTypesRaw = Config.Bind("General", "Excluded Object Types", ConsignmentTableType.ToString(),
            "Comma-separated EObjectType numbers that SinglesSlinger must skip. " +
            "Default is the Consignment Table (1792627021). Add other mods' table IDs here if needed.");
        _debug = Config.Bind("General", "Debug Logging", false,
            "Log how many tables were hidden from each SinglesSlinger run.");

        ParseExcludedTypes();
        _excludedTypesRaw.SettingChanged += (_, _) => ParseExcludedTypes();

        if (!Chainloader.PluginInfos.ContainsKey(SinglesSlingerGuid))
        {
            Log.LogInfo("SinglesSlinger is not installed. Nothing to patch.");
            return;
        }

        _harmony = new Harmony(Guid);
        var postfix = new HarmonyMethod(typeof(Plugin), nameof(WrapPlacementCoroutine));
        int patched = 0;
        foreach (string target in PlacementCoroutines)
        {
            MethodInfo method = AccessTools.Method(target);
            if (method == null || method.ReturnType != typeof(IEnumerator))
            {
                Log.LogWarning($"Could not find {target} (SinglesSlinger version changed?). That routine is not filtered.");
                continue;
            }
            _harmony.Patch(method, postfix: postfix);
            patched++;
        }

        string consignment = Chainloader.PluginInfos.ContainsKey(ConsignmentGuid) ? "Consignment detected" : "Consignment not installed";
        Log.LogInfo($"Patched {patched}/{PlacementCoroutines.Length} SinglesSlinger placement routines ({consignment}).");
    }

    private void OnDestroy() => _harmony?.UnpatchSelf();

    private static void ParseExcludedTypes()
    {
        var set = new HashSet<int>();
        foreach (string part in (_excludedTypesRaw.Value ?? "").Split(new[] { ',', ';', ' ' }, StringSplitOptions.RemoveEmptyEntries))
        {
            if (int.TryParse(part.Trim(), out int id)) set.Add(id);
            else Log.LogWarning($"Ignoring invalid object type '{part}' in Excluded Object Types.");
        }
        _excludedTypes = set;
    }

    // Postfix: SinglesSlinger's coroutine methods only build the iterator. Wrap it before Unity starts it.
    private static void WrapPlacementCoroutine(ref IEnumerator __result, MethodBase __originalMethod)
    {
        if (__result != null && _enabled.Value)
            __result = new FilteredShelfRun(__result, __originalMethod.Name);
    }

    internal static bool IsExcluded(CardShelf shelf)
    {
        if (!shelf) return false;
        if (_excludedTypes.Contains((int)shelf.m_ObjectType)) return true;
        // Fallback in case a future Consignment version changes its type ID.
        return shelf.GetComponent(ConsignmentMarkerComponent) != null;
    }

    private sealed class FilteredShelfRun : IEnumerator
    {
        private readonly IEnumerator _inner;
        private readonly string _label;
        private bool _started;

        public FilteredShelfRun(IEnumerator inner, string label)
        {
            _inner = inner;
            _label = label;
        }

        public object Current => _inner.Current;

        public bool MoveNext()
        {
            if (_started) return _inner.MoveNext();
            _started = true;

            ShelfManager manager = CSingleton<ShelfManager>.Instance;
            List<CardShelf> real = manager ? manager.m_CardShelfList : null;
            if (real == null) return _inner.MoveNext();

            if (_debug.Value) DumpShelves(real);

            List<CardShelf> filtered = real.Where(s => !IsExcluded(s)).ToList();
            if (filtered.Count == real.Count) return _inner.MoveNext();

            if (_debug.Value)
                Log.LogInfo($"{_label}: hiding {real.Count - filtered.Count} of {real.Count} card tables from SinglesSlinger.");

            // SinglesSlinger captures the list reference here, on its first step, and iterates that reference
            // for the rest of the run. Restore the real list right away, before any other code can run.
            manager.m_CardShelfList = filtered;
            try { return _inner.MoveNext(); }
            finally { manager.m_CardShelfList = real; }
        }

        public void Reset() => _inner.Reset();
    }

    private static MethodInfo _slingerIsVintage;

    // Debug only: log every card table as SinglesSlinger would judge it, so we can see why slots are skipped.
    private static void DumpShelves(List<CardShelf> shelves)
    {
        _slingerIsVintage ??= AccessTools.Method("SinglesSlinger.PatchIt:IsVintageTable");
        Log.LogInfo($"--- {shelves.Count} card tables in ShelfManager.m_CardShelfList ---");
        for (int i = 0; i < shelves.Count; i++)
        {
            CardShelf s = shelves[i];
            if (!s) { Log.LogInfo($"[{i}] <destroyed>"); continue; }
            try
            {
                bool vintage = _slingerIsVintage != null && (bool)_slingerIsVintage.Invoke(null, new object[] { s });
                var slots = s.GetCardCompartmentList();
                int empty = 0, notForSale = 0, occupied = 0;
                foreach (var c in slots)
                {
                    if (!c) continue;
                    if (c.m_ItemNotForSale) notForSale++;
                    if (c.m_StoredCardList.Count > 0) occupied++; else empty++;
                }
                Log.LogInfo($"[{i}] name='{s.name}' type={s.m_ObjectType} ({(int)s.m_ObjectType}) excluded={IsExcluded(s)} " +
                            $"slingerSeesVintage={vintage} boxed={s.GetIsBoxedUp()} shelfNotForSale={s.m_ItemNotForSale} " +
                            $"slots={slots.Count} empty={empty} occupied={occupied} slotNotForSale={notForSale}");
            }
            catch (Exception e)
            {
                Log.LogInfo($"[{i}] name='{s.name}' dump failed: {e.Message}");
            }
        }
    }
}
