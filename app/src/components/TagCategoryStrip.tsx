"use client";

export type VisitFilter = "all" | "new" | "visited";
export type TagState = "include" | "exclude";

export default function TagCategoryStrip({ tags, states, visitFilter, onVisitFilter, onTag, groupMode = false }: {
  tags: string[];
  states: Partial<Record<string, TagState>>;
  visitFilter: VisitFilter;
  onVisitFilter: (filter: VisitFilter) => void;
  onTag: (tag: string) => void;
  groupMode?: boolean;
}) {
  const chip = "gw-state gw-chip min-h-[44px] shrink-0 rounded-full px-4 text-sm font-medium";
  const newLabel = groupMode ? "New to everyone coming" : "New to me";
  return (
    <div aria-label="Category filters" className="my-3 flex gap-2 overflow-x-auto py-1 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
      {([["all", "All"], ["new", newLabel], ["visited", "Visited"]] as const).map(([filter, label]) => (
        <button key={filter} type="button" aria-pressed={visitFilter === filter}
          onClick={() => onVisitFilter(visitFilter === filter ? "all" : filter)}
          className={`${chip} ${visitFilter !== filter ? "bg-sand" : filter === "visited" ? "bg-sage text-white" : "bg-mist text-primary-active"}`}><span>{label}</span></button>
      ))}
      {tags.map((tag) => {
        const state = Object.hasOwn(states, tag) ? states[tag] : undefined;
        return <button key={tag} type="button" aria-label={`${tag}: ${state ?? "off"}`} onClick={() => onTag(tag)}
          className={`${chip} ${state === "include" ? "bg-mist text-primary-active" : state === "exclude" ? "bg-error/10 text-error" : "bg-sand"}`}>
          <span>{state === "exclude" ? <>× <del>{tag}</del></> : tag}</span>
        </button>;
      })}
    </div>
  );
}
