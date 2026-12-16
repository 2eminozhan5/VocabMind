class Profile {
  final String level, purpose, method;
  final int? newWords,repeatWords;
  const Profile(this.level,this.purpose,this.method,{this.newWords,this.repeatWords});
  Profile withLevel(String l)=>Profile(l,purpose,method,newWords:newWords,repeatWords:repeatWords);
  static const levels = ['A1','A2','B1','B2'];
  static const purposes = ['Günlük konuşma','Akademik eğitim','İş hayatı','Seyahat','Sınav hazırlığı','Genel gelişim'];
  static const methods = ['Kelime kartları','Dinleyerek','Yazarak','Test çözerek','Karışık'];
  static const topics = [
    'friend family morning bread eat drink sleep help listen play invite happy message advice habit patient',
    'school book read write learn explain compare evaluate justify demonstrate investigate evidence perspective significant',
    'help prepare manage support develop opportunity solution decision responsible efficient reliable requirement priority',
    'water house door journey ticket bridge island weather arrive wait carry crowded cheap experience adapt',
    'read learn write mistake choose improve careful achieve progress challenge distinguish accurate estimate assumption',
    '',
  ];
  Map<String,dynamic> toJson() => {'level':level,'purpose':purpose,'method':method,if(newWords!=null)'newWords':newWords,if(repeatWords!=null)'repeatWords':repeatWords};
  static Profile? read(dynamic data) {
    if (data is! Map || !levels.contains(data['level']) || !purposes.contains(data['purpose']) || !methods.contains(data['method'])) return null;
    final n=data['newWords'],r=data['repeatWords'];
    final valid=n is int&&r is int&&n>=0&&r>=0&&n+r>=1&&n+r<=100;
    return Profile(data['level'] as String,data['purpose'] as String,data['method'] as String,newWords:valid?n as int:null,repeatWords:valid?r as int:null);
  }
  int rank(String grade,String english,bool weak) {
    final distance = (levels.indexOf(grade)-levels.indexOf(level)).abs();
    final topic = topics[purposes.indexOf(purpose)].split(' ').contains(english.trim().toLowerCase());
    return distance*4 + (weak ? 0 : 2) + (topic ? 0 : 1);
  }
  static String estimate(int correct) => correct>=9 ? 'B2' : correct>=7 ? 'B1' : correct>=4 ? 'A2' : 'A1';
  int mode(int turn) => [-1,4,2,0,[-1,0,2,4][turn%4]][methods.indexOf(method)];
}
