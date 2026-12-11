class_name CardData
extends Resource

## 一張「調查與干涉牌」的資料。效果寫在 train_car.gd 的 play()，這裡只放可在檢視器調的數值與文字。

@export var id := ""
@export var title := ""
@export_range(0, 3) var cost := 1
@export_enum("位移與視角", "干擾與試探", "推論與封印") var category := 0
@export_multiline var description := ""
## 固定牌不進牌庫，每回合都在手邊（指認、緊急門把）。
@export var fixed := false
