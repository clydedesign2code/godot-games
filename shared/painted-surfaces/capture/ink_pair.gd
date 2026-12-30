extends SceneTree
## Render two real 3D views at the same instant. Write into a new empty folder.
const Ink = preload("res://ink_study.gd")
class InkHost extends Node3D:
    var font:SystemFont
    var serif:SystemFont
const BG := Color("f6f1e4")
const SEAL := Color("a5472c")
const DARK := Color("173937")
const MUTE := Color("516b64")
var font := SystemFont.new()
var serif := SystemFont.new()
var canvas:CanvasLayer
var labels:Control
var track:ColorRect
var clock:Label
var pair:=[]
var folder:String
var proof:=false
var count:=0
var invalid:=false
func _initialize():
    call_deferred("run")

func panel(x:int,y:int,w:int,h:int,col:Color,into:Node=null)->ColorRect:
    var r:=ColorRect.new()
    r.color=col
    r.position=Vector2(x,y)
    r.size=Vector2(w,h)
    r.mouse_filter=Control.MOUSE_FILTER_IGNORE
    if into==null: into=labels
    into.add_child(r)
    return r

func put(s:String,x:int,y:int,sz:int,ink:Color=DARK,song:=false)->Label:
    var l:=Label.new()
    l.text=s
    l.position=Vector2(x,y)
    l.add_theme_color_override("font_color",ink)
    l.add_theme_font_size_override("font_size",sz)
    l.add_theme_font_override("font",serif if song else font)
    labels.add_child(l)
    return l

func make_pair():
    font.font_names=PackedStringArray(["PingFang TC","Microsoft JhengHei","Noto Sans CJK TC","Arial"])
    serif.font_names=PackedStringArray(["Songti TC","STSong","Noto Serif CJK TC","Times New Roman"])
    canvas=CanvasLayer.new()
    root.add_child(canvas)
    panel(0,0,1600,1000,BG,canvas)
    for i in 2:
        var vp:=SubViewport.new()
        vp.size=Vector2i(744,588)
        vp.own_world_3d=true
        vp.msaa_3d=Viewport.MSAA_2X
        vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
        var rect:=TextureRect.new()
        rect.position=Vector2(44+768*i,200)
        rect.size=vp.size
        canvas.add_child(rect)
        rect.add_child(vp)
        rect.texture=vp.get_texture()
        var lab:=Ink.new()
        var host=InkHost.new()
        host.font=font
        host.serif=serif
        vp.add_child(host)
        host.add_child(lab)
        lab.overlay=false
        pair.append(lab)
    labels=Control.new()
    canvas.add_child(labels)

func layout(chapter:int):
    for c in labels.get_children():c.free()
    var cart:bool=chapter%2==0
    var single:bool=chapter>=2
    panel(48,39,7,67,SEAL)
    put("急停" if cart else "啟輪",79,25,48,DARK,true)
    put("0%d    /    0 4"%(chapter+1),82,86,16,SEAL)
    put("只調筆頭含水" if single else "同一個動作，換一種筆法",273,38,28,DARK,true)
    put("鏡位、時間、顏色與筆路相同。"+("只調一個數值，保留其餘配方。" if single else "兩邊同時起筆、收筆。"),274,81,18,MUTE)
    put("墨 點 庭 院",1386,39,25,DARK,true)
    put("I N K     /     3 D",1388,82,16,SEAL)
    panel(44,131,1512,1,Color("c7baa5"))
    for i in 2:
        var lab=pair[i]
        lab.build(3 if cart else 4)
        lab.playing=false
        lab.view_id=1 if single else 0
        lab.view()
        if cart:
            lab.world.center=Vector3(-.052,.32,1.72) if single else Vector3(.255,.50,1.65)
            lab.world.zoom=1.07 if single else 1.64
            lab.world.eye=-13. if single else -8.
            lab.world.pitch=10.
        else:
            lab.world.focal=Vector3(-1.88,2.52,.04) if single else Vector3(-1.07,1.92,.1)
            lab.world.cam.size=2.40 if single else 4.54
            lab.world.angle=-16. if single else 8.
            lab.world.tilt=8.
        lab.world.swing(0.)
        var base=lab.options.duplicate()
        if i==1:
            if single:
                base.water=.92 if cart else .05
            else:
                base={"style":"wash" if cart else "point","opacity":base.opacity,"tint":base.tint,"seed":base.seed}
            lab.refresh(base)
        var style="中鋒飛白" if lab.options.style=="point" else "濕底破墨"
        var x:int=44+768*i
        put("原筆" if i==0 else "對照",x+2,153,19,SEAL)
        put(style,x+71,145,30,DARK,true)
        put("含水  %.2f   /   紙濕  %.2f"%[lab.options.water,lab.options.damp],x+506,153,18,MUTE)
    put(["看後輪下方，向後揚起的筆勢像乾土，還是煙？","沿著第一個輪斗看，注意弧頂的淡邊。","加水之後，原本露出地色的縫隙變少了。","筆頭調乾，底紙仍濕。留意外緣還留下多少暈色。"][chapter],46,825,29,DARK,true)
    put(["從接觸點起筆，放開時讓尾端收細。","轉順之後，讓木頭本身重新成為主角。","兩張圖都保留了地面擦痕與飛起的土點。","外圈的細筆保留，只比較輪斗旁的那一筆。"][chapter],47,878,20,MUTE)
    clock=put("",1325,835,21,SEAL)
    panel(45,945,1510,5,Color("dbd2c2"))
    track=panel(45,945,0,5,SEAL)
    for i in 2:
        pair[i].pose(0.0)

func pose(ch:int,k:int):
    var peak:float=.943 if ch%2==0 else 1.34
    var times:Array=[.28,.65,peak,peak,1.29,1.91] if ch%2==0 else [0.,.70,peak,peak,1.77,2.45]
    if ch==2:times[0]=.555
    var cuts:=[0,24,64,88,113,137]
    var moment:=0.
    for i in 5:
        if k>=cuts[i] and k<=cuts[i+1]:
            moment=lerpf(times[i],times[i+1],float(k-cuts[i])/(cuts[i+1]-cuts[i]))
            break
    for lab in pair:
        lab.pose(moment)
    var a=pair[0]
    var b=pair[1]
    if (not a.hero.mesh_node().global_transform.is_equal_approx(b.hero.mesh_node().global_transform)
        or not a.world.cam.global_transform.is_equal_approx(b.world.cam.global_transform)
        or a.world.cam.size!=b.world.cam.size or a.t!=b.t or a.options.seed!=b.options.seed
        or a.options.tint!=b.options.tint or a.options.opacity!=b.options.opacity or a.width!=b.width):
        invalid=true
    if (ch%2==0 and a.props.cart.transform!=b.props.cart.transform) or (ch%2==1 and a.world.rotor.transform!=b.world.rotor.transform): invalid=true
    if ch>1:
        var opts:Dictionary=b.options.duplicate()
        opts.water=a.options.water
        if opts!=a.options: invalid=true
    clock.text=("定格" if k>=64 and k<=88 else "動作")+"    %.3f 秒"%moment
    track.size.x=1510.0*(moment-times[0])/(times[-1]-times[0])

func frame():
    await process_frame
    RenderingServer.force_draw(false,1./30.)

func run():
    var args=OS.get_cmdline_user_args()
    if (args.size() not in [1,2] or (args.size()==2 and args[1]!="--stills")
        or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0])
        or not DirAccess.get_files_at(args[0]).is_empty()):
        printerr("Pass an empty absolute output directory and optionally --stills.")
        quit(4)
        return
    folder=args[0]
    proof="--stills" in args
    make_pair()
    for ch in 4:
        layout(ch)
        for i in 3: await frame()
        for k in 138:
            if proof and not k in [0,39,78,129]: continue
            pose(ch,k)
            await frame()
            var pic=root.get_texture().get_image()
            var name=folder.path_join("f%04d"%(ch*138+k))
            var result=pic.save_png(name+".png") if proof else pic.save_jpg(name+".jpg",.97)
            if result!=OK or invalid:
                push_error("Could not save an aligned pair "+name)
                quit(7)
                return
            count+=1
        print("DUO ",ch," ",count)
    canvas.queue_free()
    await frame()
    print("PAIR_FILM_DONE frames=",count," aligned=",not invalid)
    quit(0 if count==(16 if proof else 552) else 6)
