class SpiralPlan {
  final List<int> ids;
  final List<int> remaining;
  final bool done;
  final bool finished;
  final int fresh;
  int get repeats => ids.length - fresh;
  SpiralPlan(this.ids,this.remaining,this.done,this.finished,this.fresh);

  static SpiralPlan build(Iterable<int> source, Iterable<Map<String,dynamic>> history, DateTime now, {int goal = 3, Map<int,int>? ranks}) {
    final ordered = source.toSet().toList()..sort();
    if(ranks!=null) {
      final priority=ranks;
      ordered.sort((a,b){
        final d=(priority[a]??0).compareTo(priority[b]??0);
        return d==0 ? a.compareTo(b) : d;
      });
    }
    DateTime date(DateTime t) => DateTime.utc(t.year,t.month,t.day);
    final today = date(now);
    final visits = <int,Set<DateTime>>{};
    final activeDays = <DateTime>{};
    final answered = <int>{};
    var done = false;
    for (final row in history) {
      if (row['spiral'] != true) continue;
      final day = date(DateTime.fromMillisecondsSinceEpoch(row['time'] as int));
      if (day.isAfter(today)) continue;
      final id = row['wordId'] as int;
      if (day == today) {
        answered.add(id);
        if (row['end'] == true) done = true;
      } else {
        activeDays.add(day);
        visits.putIfAbsent(id, () => <DateTime>{}).add(day);
      }
    }
    int count(int id) => visits[id]?.length ?? 0;
    final limit = goal.clamp(1,100).toInt();
    // Three consecutive group sizes sum to the target (e.g. 4,3,3).
    final quota = limit ~/ 3 + (activeDays.length % 3 < limit % 3 ? 1 : 0);
    final ids = ordered.where(answered.contains).toList();
    if (!done && ids.length < limit) {
      ids.addAll(ordered.where((id) => !answered.contains(id) &&
          count(id)>0 && count(id)<3).take(limit-ids.length));
      final used = ids.where((id) => count(id)==0).length;
      final budget = (quota-used).clamp(0,limit-ids.length).toInt();
      final slots = ids.isEmpty && budget==0 ? 1 : budget;
      ids.addAll(ordered.where((id) => !answered.contains(id) &&
          count(id)==0).take(slots));
    }
    final fresh = ids.where((id) => count(id)==0).length;
    final left = ids.where((id)=>!answered.contains(id)).toList();
    final finished = ordered.isNotEmpty && ordered.every((id) =>
        count(id) + (answered.contains(id) ? 1 : 0) >= 3);
    return SpiralPlan(ids,done ? <int>[] : left,done || left.isEmpty,finished,fresh);
  }
}
