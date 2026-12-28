part of 'main.dart';

bool running = true;
double density = 0.5;
int listOffset = 0, listSelection = 0;
final animationClock = Stopwatch()..start();
void toggleAnimation() { running = !running; if (running) { animationClock.start(); } else { animationClock.stop(); } }

void testAction(int code) {
  if(page == 4) {
    if(code == 28) toggleAnimation();
    if(code == 103) density = (density + .1).clamp(0,1);
    if(code == 108) density = (density - .1).clamp(0,1);
  } else if(page == 5) {
    if(code == 103 || code == 108) {
      listSelection = (listSelection + (code == 103 ? -1 : 1)).clamp(0,99);
      listOffset = (listSelection - 4).clamp(0,90);
    }
    if(code == 28) dialog = !dialog;
  }
  PlatformDispatcher.instance.scheduleFrame();
}
bool dialog = false;

void testTap(Offset point, Offset delta) {
  if(page == 4) {
    if(point.dy >= 956) {
      if(point.dx < 360) toggleAnimation();
      else density = ((point.dx - 380)/280).clamp(0,1);
    }
  } else if(page == 5) {
    if(dialog) {dialog = false;}
    else if(delta.dy.abs() > 35) {
      listOffset = (listOffset - (delta.dy/82).round()).clamp(0,90);
    } else if(point.dy >= 250 && point.dy < 1070){
      listSelection = (listOffset + (point.dy-250)~/82).clamp(0,99);
      dialog = true;
    }
  } else if(page == 6) {
    if(tetrisAuto) {
      if(delta.distance < 35 && point.dy < 900) {
        tetrisTakeOver();
      } else if(point.dy >= 956) {
        if(point.dx < 360) tetrisPaused = !tetrisPaused;
        else tetrisLevel = (1 + (((point.dx - 384) / 280).clamp(0.0, 1.0) * 9).round()).clamp(1, 10);
      }
    } else if(point.dy >= 956) {
      final idx = ((point.dx - 30) / 134).floor().clamp(0, 4);
      if(idx == 0) tetrisMove(-1);
      else if(idx == 1) tetrisRotate();
      else if(idx == 2) tetrisMove(1);
      else if(idx == 3) tetrisHardDrop();
      else tetrisToAuto();
    }
  }
  PlatformDispatcher.instance.scheduleFrame();
}

void drawTests(Canvas c,
    void Function(double,double,double,double,int,[double]) box,
    void Function(String,double,double,double,[int,bool]) label) {
  if(page == 4) {
    box(30,154,660,780,panel,28);
    label('动态图形与混合渲染',62,184,29);
    final t = animationClock.elapsedMilliseconds/1000;
    final bounds = Rect.fromLTWH(50,240,620,650);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(bounds,const Radius.circular(24)));
    c.drawRect(bounds,Paint()..shader=Gradient.linear(bounds.topLeft,bounds.bottomRight,
      const [Color(0xff101e3a),Color(0xff3b2463),Color(0xff132d32)],
      const [0.0,0.55,1.0]));
    for(int i=0;i<70;i++){
      final sx=50.0+(i*97%620);
      final sy=240.0+((i*53+t*(8+(i%5)*4))%650);
      c.drawCircle(Offset(sx,sy),0.8+(i%3)*0.6,
        Paint()..color=Color.fromARGB(70+(i%4)*35,180,220,255));
    }
    c.save();
    c.translate(360,565);
    for(int k=0;k<3;k++){
      c.save();
      c.rotate(t*(0.28+k*0.12)*(k.isEven?1:-1)+k*0.8);
      c.drawOval(Rect.fromCenter(center:Offset.zero,width:500.0-k*80,height:190.0-k*26),
        Paint()..style=PaintingStyle.stroke..strokeWidth=2
          ..color=Color.fromARGB(42+k*16,126,200,255));
      c.restore();
    }
    c.restore();
    final count = 20+(density*180).round();
    for(int i=0;i<count;i++){
      final angle=i*2.39996+t*(i.isEven?0.55:-0.38);
      final radius=20+((i*37)%270);
      final p=Offset(360+cos(angle)*radius,565+sin(angle)*radius);
      final r=8.0+(i%7)*3;
      c.drawCircle(p,r,Paint()..color=Color.fromARGB(155,80+i%170,120+i%130,230));
    }
    const cubeV=[
      [-1.0,-1.0,-1.0],[1.0,-1.0,-1.0],[1.0,1.0,-1.0],[-1.0,1.0,-1.0],
      [-1.0,-1.0,1.0],[1.0,-1.0,1.0],[1.0,1.0,1.0],[-1.0,1.0,1.0]
    ];
    const cubeE=[
      [0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],
      [0,4],[1,5],[2,6],[3,7]
    ];
    final ay=t*0.75, ax=t*0.52;
    final cubePts=cubeV.map((v){
      final x1=v[0]*cos(ay)+v[2]*sin(ay);
      final z1=-v[0]*sin(ay)+v[2]*cos(ay);
      final y1=v[1]*cos(ax)-z1*sin(ax);
      final z2=v[1]*sin(ax)+z1*cos(ax);
      final s=250/(z2+5.2);
      return Offset(360+x1*s,555+y1*s);
    }).toList();
    for(int i=0;i<cubeE.length;i++){
      final a=cubePts[cubeE[i][0]], b=cubePts[cubeE[i][1]];
      c.drawLine(a,b,Paint()
        ..color=Color.fromARGB(105,i.isEven?82:128,i.isEven?227:172,i.isEven?186:255)
        ..strokeWidth=i.isEven?2.2:1.4);
    }
    for(int i=0;i<cubePts.length;i++){
      c.drawCircle(cubePts[i],6,Paint()..color=const Color(0x3352e3ba));
      c.drawCircle(cubePts[i],2.8,Paint()..color=const Color(0xddb8fff0));
    }
    final wave=Path()..moveTo(50,790);
    for(int i=0;i<=620;i+=5) {
      wave.lineTo(50.0+i,790+sin(i/43+t*2)*42+cos(i/19-t)*12);
    }
    wave.lineTo(670,890);wave.lineTo(50,890);wave.close();
    c.drawPath(wave,Paint()..shader=Gradient.linear(const Offset(50,720),const Offset(50,890),
      const [Color(0x9952e3ba),Color(0x0080acff)]));
    c.restore();
    label('$count 个动态图元',62,895,24,muted);
    box(30,956,310,144,track,24);
    label(running?'暂停动画':'继续动画',88,1000,29,mint);
    box(360,956,330,144,track,24);
    label('密度  ${(density*100).round()}%',384,978,24);
    box(384,1043,280,12,panel);
    box(384,1043,280*density,12,blue);
  } else {
    box(30,154,660,920,panel,28);
    label('滚动列表 / 100 项模拟数据',58,180,28);
    label('上下键选择 · 确认查看',58,218,21,muted);
    c.save();
    c.clipRect(const Rect.fromLTWH(46,250,628,820));
    for(int i=0;i<10;i++){
      final n=listOffset+i;
      final y=250.0+i*82;
      box(46,y+3,628,74,n==listSelection?track:panel,12);
      box(60,y+13,54,54,n%3==0?mint:n%3==1?blue:amber,10);
      label('${n+1}',70,y+25,22,0xff0b1320);
      label('设备节点 ${(n+1).toString().padLeft(3,'0')}',130,y+10,26);
      label('模拟数据 · ${(n*17)%100}% 负载',130,y+44,19,muted);
      label(n%5==0?'告警':'在线',656,y+27,22,n%5==0?amber:mint,true);
    }
    c.restore();
    box(682,250,5,820,track);
    box(682,250+738*listOffset/90,5,82,blue);
    label('第 ${listOffset+1}–${listOffset+10} 项',58,1090,22,muted);
    if(dialog){
      c.drawRect(const Rect.fromLTWH(0,0,720,1152),Paint()..color=const Color(0xaa000000));
      box(70,380,580,450,0xff26384e,30);
      label('设备节点 ${listSelection+1}',108,420,36);
      label('交互测试详情',108,490,25,muted);
      label('当前负载  ${(listSelection*17)%100}%',108,554,30,mint);
      label('状态   ${listSelection%5==0?'告警':'在线'}',108,620,29);
      box(108,710,504,76,track,20);
      label('关闭 (确认键)',235,728,27);
    }
  }
}

