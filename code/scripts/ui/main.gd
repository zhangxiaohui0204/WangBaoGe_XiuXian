extends Control
## 主界面编排：组装顶栏 / 客流 / 柜台 / 货架 / 底栏，处理营业流程。
## 只做表现与交互；数值判定在 systems/，状态在 GameState 单例。

const StorySystem = preload("res://scripts/systems/story.gd")
const EndingsSystem = preload("res://scripts/systems/endings.gd")
const AchievementsSystem = preload("res://scripts/systems/achievements.gd")
const DailySystem = preload("res://scripts/systems/daily_tasks.gd")
const DecorationSystem = preload("res://scripts/systems/decorations.gd")
const TutorialSystem = preload("res://scripts/systems/tutorial.gd")
const EndingPanelScript = preload("res://scripts/ui/ending_panel.gd")

var MOOD_TEXT := {
    "happy": "（眉开眼笑）",
    "thinking": "（眯着眼盘算）",
    "angry": "（脸色发沉）",
    "confused": "（一脸茫然）",
    "ashamed": "（讪讪地摸了摸钱袋）",
}

# —— 运行时流程状态 ——
var goods_order: Array = []
var queue: Array = []
var current: Dictionary = {}
var basket: Array = []
var peddler: Dictionary = {}
var appraised: Dictionary = {}
var offered_price := 0
var counter_price := 0
var phase := "idle" # idle / serving / counter
var guest_mood := "happy"
var dialogue_text := ""
var hint_text := ""
var _session_active := false
var _pending_load_payload: Dictionary = {}
var _pending_legacy: Dictionary = {}
var _auto_save_timer: Timer

# —— 面板组件 ——
var top_bar: TopBar
var queue_panel: QueuePanel
var counter_panel: CounterPanel
var shelf_panel: ShelfPanel
var bottom_bar: BottomBar
var manage_panel: ManagePanel
var title_screen: TitleScreen
var faction_picker: FactionPicker
var save_slot_panel: SaveSlotPanel
var story_panel: StoryPanel
var ending_panel


func _ready() -> void:
    UITheme.install_font()
    _build_ui()
    if get_tree() != null:
        get_tree().auto_accept_quit = false
    _start_new_game(false)
    var migration := SaveManager.migrate_legacy()
    title_screen.open(migration)

    _auto_save_timer = Timer.new()
    _auto_save_timer.wait_time = 300.0
    _auto_save_timer.one_shot = false
    _auto_save_timer.timeout.connect(_on_auto_save_tick)
    add_child(_auto_save_timer)
    _auto_save_timer.start()


# ────────────────────────── 界面搭建 ──────────────────────────

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = UITheme.C_BG
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)

    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.offset_left = 14
    root.offset_top = 14
    root.offset_right = -14
    root.offset_bottom = -14
    root.add_theme_constant_override("separation", 10)
    add_child(root)

    top_bar = TopBar.new()
    top_bar.rules_pressed.connect(_on_rules)
    top_bar.upgrade_pressed.connect(_on_upgrade_shop)
    top_bar.breakthrough_pressed.connect(_on_breakthrough)
    top_bar.story_pressed.connect(_on_story)
    top_bar.ending_pressed.connect(_on_ending)
    root.add_child(top_bar)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 10)
    root.add_child(body)

    queue_panel = QueuePanel.new()
    queue_panel.resolve_event.connect(_on_resolve_event)
    body.add_child(queue_panel)

    counter_panel = CounterPanel.new()
    counter_panel.remove_basket.connect(_on_remove_basket)
    counter_panel.peddler_buy.connect(_on_peddler_buy)
    counter_panel.peddler_haggle.connect(_on_peddler_haggle)
    counter_panel.peddler_appraise.connect(_on_peddler_appraise)
    counter_panel.barter_requested.connect(_on_barter)
    body.add_child(counter_panel)

    shelf_panel = ShelfPanel.new()
    shelf_panel.goods_pressed.connect(_on_goods_pressed)
    shelf_panel.restock_confirmed.connect(_on_restock_confirmed)
    body.add_child(shelf_panel)

    bottom_bar = BottomBar.new()
    bottom_bar.next_pressed.connect(_on_next_customer)
    bottom_bar.peddler_pressed.connect(_on_call_peddler)
    bottom_bar.price_step.connect(_on_price_step)
    bottom_bar.market_pressed.connect(_on_market_price)
    bottom_bar.quote_pressed.connect(_on_quote)
    bottom_bar.accept_pressed.connect(_on_accept_counter)
    bottom_bar.leave_pressed.connect(_on_customer_leave)
    bottom_bar.clear_basket.connect(_on_clear_basket)
    bottom_bar.manage_pressed.connect(_on_manage)
    bottom_bar.close_pressed.connect(_on_close_shop)
    bottom_bar.save_pressed.connect(_on_save)
    bottom_bar.skip_tutorial_pressed.connect(_on_skip_tutorial)
    bottom_bar.load_pressed.connect(_on_load)
    root.add_child(bottom_bar)

    manage_panel = ManagePanel.new()
    manage_panel.close_pressed.connect(_on_manage_close)
    manage_panel.hire_requested.connect(_on_hire_employee)
    manage_panel.train_requested.connect(_on_train_employee)
    manage_panel.daily_claim_requested.connect(_on_claim_daily)
    manage_panel.decoration_buy_requested.connect(_on_decoration_request)
    manage_panel.fire_requested.connect(_on_fire_employee)
    manage_panel.build_requested.connect(_on_build_crafting)
    manage_panel.assign_requested.connect(_on_assign_employee)
    manage_panel.unassign_requested.connect(_on_unassign_employee)
    manage_panel.craft_requested.connect(_on_craft_recipe)
    manage_panel.faction_pick_requested.connect(_on_faction_pick_requested)
    manage_panel.sect_switch_requested.connect(_on_switch_sect)
    manage_panel.sect_support_requested.connect(_on_buy_support)
    manage_panel.sect_pay_requested.connect(_on_pay_sect_debt)
    manage_panel.auction_bid_requested.connect(_on_auction_bid)
    manage_panel.commission_accept_requested.connect(_on_accept_commission)
    manage_panel.commission_deliver_requested.connect(_on_deliver_commission)
    manage_panel.consign_requested.connect(_on_list_consignment)
    manage_panel.withdraw_requested.connect(_on_withdraw_consignment)
    manage_panel.travel_requested.connect(_on_travel)
    manage_panel.insight_requested.connect(_on_insight)
    manage_panel.insight_allocate_requested.connect(_on_insight_allocate)
    add_child(manage_panel)

    save_slot_panel = SaveSlotPanel.new()
    save_slot_panel.slot_selected.connect(_on_slot_selected)
    add_child(save_slot_panel)

    story_panel = StoryPanel.new()
    add_child(story_panel)

    ending_panel = EndingPanelScript.new()
    ending_panel.state_changed.connect(_refresh_all)
    ending_panel.new_game_plus_requested.connect(_start_new_game_plus)
    add_child(ending_panel)

    title_screen = TitleScreen.new()
    title_screen.new_game_requested.connect(_on_title_new_game)
    title_screen.new_game_plus_requested.connect(_on_title_new_game_plus)
    title_screen.slots_requested.connect(_on_title_slots)
    title_screen.load_slot_requested.connect(_on_load_slot_requested)
    add_child(title_screen)

    faction_picker = FactionPicker.new()
    faction_picker.faction_chosen.connect(_on_faction_chosen)
    faction_picker.cancelled.connect(_on_faction_cancelled)
    add_child(faction_picker)


# ────────────────────────── 开局 / 存读档 ──────────────────────────

func _start_new_game(load_save: bool) -> void:
    if load_save:
        var recent := SaveManager.most_recent_slot()
        if not recent.is_empty():
            var payload := SaveManager.load_slot(String(recent.get("slot", "")))
            if not payload.is_empty() and GameState.from_payload(payload):
                _after_state_loaded()
                _session_active = true
                return
    GameState.new_game()
    dialogue_text = "九洲坊市，落霞街尾。\n万宝阁的门板吱呀一声推开，祖传天机算盘挂在柜台上。\n\n点下方「下一位客人」开张。"
    _after_state_loaded()


## 状态就绪后的统一收尾：货架、客流、行商、事件、拍卖与界面刷新。
func _after_state_loaded() -> void:
    GameState.legacy = EndingsSystem.merge_legacy(GameState.legacy, SaveManager.load_legacy())
    SaveManager.save_legacy(GameState.legacy)
    _rebuild_goods_order()
    if not GameState.queue.is_empty():
        queue = GameState.queue.duplicate(true)
    else:
        queue = CustomerAI.build_queue(
            GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
            Employees.queue_wait_bonus(GameState) + DecorationSystem.wait_bonus(GameState, Data.decorations), GameState.region,
            Employees.sales_budget_bonus(GameState) + DecorationSystem.budget_bonus(GameState, Data.decorations),
            DecorationSystem.customer_bonus(GameState, Data.decorations),
            GameState.faction_id(),
        )
    GameState.queue = queue
    current = {}
    basket = []
    offered_price = 0
    counter_price = 0
    phase = "idle"
    guest_mood = "happy"
    hint_text = ""
    appraised = {}
    peddler = Peddler.roll(GameState, Data.peddlers, Data.goods.values(), Data.shop_levels)
    if (GameState.events.get("pending", []) as Array).is_empty():
        GameState.events["pending"] = EventsSystem.roll_daily(
            GameState, Data.events, Data.shop_levels, Data.sects,
        )
    Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
    Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
    _refresh_all()


# ────────────────────────── 标题 / 道途 / 存档槽 ──────────────────────────

func _on_title_new_game() -> void:
    title_screen.close()
    _pending_legacy = {}
    faction_picker.open(false)


func _on_title_new_game_plus() -> void:
    title_screen.close()
    _pending_legacy = SaveManager.load_legacy()
    faction_picker.open(false)


func _on_title_slots() -> void:
    save_slot_panel.open("load")


func _on_load_slot_requested(slot: String) -> void:
    _load_slot_payload(slot)


func _on_faction_pick_requested() -> void:
    manage_panel.close()
    faction_picker.open(true)


func _on_faction_cancelled() -> void:
    faction_picker.close()
    _pending_legacy = {}
    title_screen.open({})


func _on_slot_selected(slot: String) -> void:
    if save_slot_panel.mode == "save":
        if SaveManager.save_slot(slot, GameState.to_dict()):
            _toast("已写入%s：第 %d 天。" % [SaveManager.slot_label(slot), GameState.day])
        else:
            _toast("存档失败，看看控制台报错。")
        _refresh_buttons()
        return
    _load_slot_payload(slot)


func _load_slot_payload(slot: String) -> void:
    var payload := SaveManager.load_slot(slot)
    if payload.is_empty():
        _toast("这个存档读不出来。")
        return
    var raw_state = payload.get("state", {})
    var faction = raw_state.get("faction", {}) if raw_state is Dictionary else {}
    var chosen := false
    if faction is Dictionary:
        chosen = bool((faction as Dictionary).get("chosen", false)) \
            or not String((faction as Dictionary).get("id", "")).is_empty()
    if chosen:
        _apply_payload(payload)
        return
    _pending_load_payload = payload
    title_screen.close()
    faction_picker.open(true)


func _apply_payload(payload: Dictionary) -> bool:
    if not GameState.from_payload(payload):
        _toast("存档读不出来，可能版本不兼容。")
        return false
    title_screen.close()
    _after_state_loaded()
    _session_active = true
    _toast("读档完成：第 %d 天。" % GameState.day)
    return true


func _on_faction_chosen(faction_id: String) -> void:
    faction_picker.close()
    var faction_name := String(Data.get_faction(faction_id).get("name", "道途"))

    if not _pending_load_payload.is_empty():
        var payload := _pending_load_payload
        _pending_load_payload = {}
        if not GameState.from_payload(payload):
            _toast("存档读不出来。")
            title_screen.open({})
            return
        GameState.faction = {"id": faction_id, "chosen": true}
        _after_state_loaded()
        _session_active = true
        SaveManager.save_slot(SaveManager.AUTO_SLOT, GameState.to_dict())
        _toast("已补选%s，读档完成。" % faction_name)
        return

    GameState.new_game(0, faction_id, true, _pending_legacy)
    _pending_legacy = {}
    dialogue_text = "你以%s弟子的身份盘下这间铺子。\n九洲坊市，落霞街尾。\n\n点下方「下一位客人」开张。" % faction_name
    _after_state_loaded()
    _session_active = true
    SaveManager.save_slot(SaveManager.AUTO_SLOT, GameState.to_dict())
    _toast("已入%s，开张。" % faction_name)


# ────────────────────────── 自动存档 ──────────────────────────

func _can_auto_save() -> bool:
    if not _session_active:
        return false
    if title_screen == null or title_screen.visible:
        return false
    if faction_picker != null and faction_picker.visible:
        return false
    if save_slot_panel != null and save_slot_panel.visible:
        return false
    if not current.is_empty() or phase != "idle":
        return false
    return true


func _on_auto_save_tick() -> void:
    if _can_auto_save():
        SaveManager.save_slot(SaveManager.AUTO_SLOT, GameState.to_dict())


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        if _can_auto_save():
            SaveManager.save_slot(SaveManager.AUTO_SLOT, GameState.to_dict())
        if get_tree() != null:
            get_tree().quit()


# ────────────────────────── 营业流程 ──────────────────────────

func _on_next_customer() -> void:
    if phase == "peddler":
        _toast("先送走行商，再招呼下一位。")
        return
    if queue.is_empty():
        _toast("今天没人再上门了，结账收店吧。")
        return
    if GameState.time_left <= 0:
        _toast("今日时辰用尽，先结账收店；伙计会在收店时代接部分客人。")
        return
    var next_one = queue.pop_front()
    if not (next_one is Dictionary):
        return
    var time := Employees.advance_time(GameState, queue, Data.goods.values())
    queue = time.get("queue", [])
    GameState.queue = queue
    current = next_one
    phase = "serving"
    guest_mood = "happy"
    basket = []
    offered_price = 0
    counter_price = 0

    var who := String(current.get("name", "客人"))
    EventBus.customer_entered.emit(who)
    dialogue_text = "%s\n%s" % [
        String(current.get("greet_line", "")),
        String(current.get("hint_line", "")),
    ]
    var notes: Array = []
    if int(time.get("served", 0)) > 0:
        notes.append("伙计代接 %d 位" % int(time.get("served", 0)))
    if int(time.get("left", 0)) > 0:
        notes.append("%d 位等不及走了" % int(time.get("left", 0)))
    var extra := ""
    if not notes.is_empty():
        extra = "；" + "，".join(notes)
    _toast("这一单他最多要 %d 件，可以多选%s。" % [int(current.get("want_count", 1)), extra])
    _refresh_all()


func _on_call_peddler() -> void:
    if peddler.is_empty():
        _toast("今天没有行商上门。")
        return
    if not current.is_empty():
        _toast("先接待完眼前的客人。")
        return
    if GameState.time_left <= 0:
        _toast("今日时辰用尽，行商明天再来。")
        return
    var time := Employees.advance_time(GameState, queue, Data.goods.values())
    queue = time.get("queue", [])
    GameState.queue = queue
    current = {"kind": "peddler", "name": String(peddler.get("name", "行商"))}
    phase = "peddler"
    basket = []
    offered_price = 0
    counter_price = 0
    appraised = {}
    dialogue_text = "%s\n%s" % [
        String(peddler.get("greet", "")), String(peddler.get("hint", "")),
    ]
    var notes: Array = []
    if int(time.get("served", 0)) > 0:
        notes.append("伙计代接 %d 位" % int(time.get("served", 0)))
    if int(time.get("left", 0)) > 0:
        notes.append("%d 位等不及走了" % int(time.get("left", 0)))
    var extra := ""
    if not notes.is_empty():
        extra = "；" + "，".join(notes)
    _toast("他是来卖货的。可以买、可以砍价，也可以拿自己的货换%s。" % extra)
    _refresh_all()


func _on_goods_pressed(goods_id: String) -> void:
    if phase == "peddler":
        _toast("先把行商送走，再挑货招呼客人。")
        return
    if current.is_empty():
        _toast("先招呼客人，再挑货。")
        return
    var stock := GameState.stock_of(goods_id)
    if stock <= 0:
        _toast("这件货没库存了。")
        return
    var item: Dictionary = Data.get_goods(goods_id)
    if not Trade.wants(current, goods_id):
        _toast("%s 不要这个品类。" % String(current.get("name", "客人")))
        return

    var limit := _basket_limit()
    if basket.size() >= limit:
        _toast("这单最多 %d 件，先报价或者拿掉一件。" % limit)
        return
    var in_basket := _basket_count(goods_id)
    if in_basket >= stock:
        _toast("库存不够了。")
        return

    basket.append({"id": goods_id})
    offered_price = Trade.basket_total_at_market(basket, GameState.day, GameState.seed_value)
    counter_price = 0
    phase = "serving"
    # 引导：篮子非空由 UI 上报（篮子不进存档）。
    TutorialSystem.note_action(GameState, "add_to_basket")
    dialogue_text = "你把「%s」摆到柜台上。\n%s" % [
        String(item.get("name", goods_id)),
        String(item.get("desc", "")),
    ]
    _toast("已选 %d 件，报个整单价。" % basket.size())
    _refresh_all()


func _on_remove_basket(index: int) -> void:
    if index < 0 or index >= basket.size():
        return
    basket.remove_at(index)
    offered_price = 0
    if not basket.is_empty():
        offered_price = Trade.basket_total_at_market(basket, GameState.day, GameState.seed_value)
    counter_price = 0
    phase = "serving" if not current.is_empty() else "idle"
    _refresh_all()


func _on_clear_basket() -> void:
    basket = []
    offered_price = 0
    counter_price = 0
    phase = "serving" if not current.is_empty() else "idle"
    _toast("篮子清空了。")
    _refresh_all()


func _on_peddler_buy(index: int) -> void:
    var result := Peddler.buy(GameState, peddler, index)
    if not bool(result.get("ok", false)):
        _toast(String(result.get("reason", "买不了。")))
        _refresh_all()
        return
    if String(result.get("authenticity", "genuine")) == "fake":
        _toast("花了 %d 灵石——可这手感有点轻。" % int(result.get("price", 0)))
    else:
        _toast("成交，%d 灵石。" % int(result.get("price", 0)))
    _after_peddler_action()


func _on_peddler_haggle(index: int) -> void:
    var result := Peddler.haggle(GameState, peddler, index)
    if not bool(result.get("ok", false)):
        if bool(result.get("refused", false)):
            _toast("他摇头：这价我不亏死？")
        else:
            _toast(String(result.get("reason", "砍不下来。")))
        _refresh_all()
        return
    _toast("砍到 %d 灵石成交。" % int(result.get("price", 0)))
    _after_peddler_action()


func _on_peddler_appraise(index: int) -> void:
    var items: Array = peddler.get("items", [])
    if index < 0 or index >= items.size():
        return
    appraised[index] = true
    var item: Dictionary = items[index]
    var authenticity := String(item.get("authenticity", "genuine"))
    if authenticity == "fake":
        _toast("算盘一响：这件的灵气是空的——赝品。")
    elif authenticity == "stolen":
        _toast("看不出问题，但来路……总觉得不对劲。")
    else:
        _toast("货是真的，成色也对得住这个价。")
    _refresh_all()


func _on_barter(goods_id: String) -> void:
    var result := Peddler.apply_barter(GameState, peddler, 0, goods_id, Data.goods.values())
    if not bool(result.get("ok", false)):
        _toast(String(result.get("reason", "换不成。")))
        _refresh_all()
        return
    var need_money := int(result.get("needMoney", 0))
    if need_money > 0:
        _toast("换了，另补 %d 灵石。" % need_money)
    else:
        _toast("换成了，谁也不吃亏。")
    _after_peddler_action()


func _after_peddler_action() -> void:
    var items: Array = peddler.get("items", [])
    if items.is_empty():
        peddler = {}
        current = {}
        appraised = {}
        phase = "idle"
        dialogue_text = "他把空袖子一翻，拱手走了。"
    _refresh_all()


func _on_restock_confirmed(plan: Dictionary) -> void:
    var spent := Economy.restock_manual(GameState, plan, Data.goods.values(), Data.shop_levels)
    _toast("进货花了 %d 灵石。" % spent)
    _refresh_all()


func _on_price_step(ratio: float) -> void:
    if offered_price <= 0:
        return
    var value := int(round(float(offered_price) * (1.0 + ratio)))
    if value < 1:
        value = 1
    offered_price = value
    counter_price = 0
    phase = "serving"
    _refresh_all()


func _on_market_price() -> void:
    if basket.is_empty():
        return
    offered_price = Trade.basket_total_at_market(basket, GameState.day, GameState.seed_value)
    counter_price = 0
    phase = "serving"
    _refresh_all()


func _on_quote() -> void:
    if current.is_empty() or basket.is_empty():
        return

    for item in basket:
        var exposure := GameState.exposure_check(String(item.get("id", "")))
        if bool(exposure.get("exposed", false)):
            var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
            dialogue_text = "「这%s……不对，是拿赝品糊弄我？」\n客人拂袖而去。（声望 -8）" % String(goods.get("name", "货"))
            _toast("赝品被识破了，这一单黄了。")
            guest_mood = "confused"
            current = {}
            basket = []
            offered_price = 0
            counter_price = 0
            phase = "idle"
            _refresh_all()
            return

    var result := Trade.evaluate_basket(current, basket, offered_price, GameState.reputation, GameState)
    guest_mood = String(result.get("mood", "confused"))
    var mood_text := String(MOOD_TEXT.get(guest_mood, ""))
    var outcome := String(result.get("result", "reject"))

    if outcome == "accept":
        var price := offered_price
        var names := _basket_name_list()
        var count := basket.size()
        _settle_basket(price)
        dialogue_text = "%s\n「%s，%d 灵石，成交！」" % [mood_text, names, price]
        _toast("成交：%d 件，共 %d 灵石。" % [count, price])
        return

    if outcome == "counter":
        counter_price = int(result.get("counter", offered_price))
        phase = "counter"
        dialogue_text = "%s\n「%d 灵石？太贵。%d 灵石，这一篮我都要了。」" % [
            mood_text, offered_price, counter_price,
        ]
        _toast("他整单心理价约 %d 灵石。" % int(result.get("value", 0)))
        _refresh_all()
        return

    if outcome == "cannot_afford":
        dialogue_text = "%s\n「这一篮……我可买不起。」" % mood_text
        _toast("买家底子不够，换便宜些的组合。")
        basket = []
        offered_price = 0
        counter_price = 0
        phase = "serving"
        _refresh_all()
        return

    if outcome == "not_needed":
        dialogue_text = "「这些我要不着。」%s" % mood_text
    else:
        dialogue_text = "「%d 灵石？你抢钱啊。」%s" % [offered_price, mood_text]
    _consume_patience()


func _consume_patience() -> void:
    if current.is_empty():
        return
    var patience := int(current.get("patience_left", 1)) - 1
    current["patience_left"] = patience
    current["annoyed"] = int(current.get("annoyed", 0)) + 1

    if patience <= 0:
        var who := String(current.get("name", "客人"))
        GameState.record_walkaway()
        EventBus.customer_left.emit(who, "angry")
        dialogue_text = "%s 摇摇头走了。\n（耐心耗尽，声望 -1）" % who
        guest_mood = "angry"
        current = {}
        basket = []
        offered_price = 0
        counter_price = 0
        phase = "idle"
    else:
        dialogue_text += "\n（对方耐心还剩 %d）" % patience
    _refresh_all()


func _on_accept_counter() -> void:
    if phase != "counter" or current.is_empty() or basket.is_empty():
        return
    var price := counter_price
    var count := basket.size()
    _settle_basket(price)
    dialogue_text = "你点了头。\n「%d 灵石，成交。」客人把 %d 件货一件件收进袖里。" % [price, count]
    _toast("成交（让价）：%d 件，共 %d 灵石。" % [count, price])


func _settle_basket(price: int) -> void:
    var who := String(current.get("name", "客人"))
    GameState.record_basket_deal(basket, price)
    EventBus.customer_left.emit(who, "happy")
    guest_mood = "happy"
    current = {}
    basket = []
    offered_price = 0
    counter_price = 0
    phase = "idle"
    _refresh_all()


func _on_customer_leave() -> void:
    if current.is_empty():
        return
    if phase == "peddler":
        peddler = {}
        current = {}
        appraised = {}
        phase = "idle"
        dialogue_text = "行商把袖子一收，转身走了。"
        _toast("没做成这笔。")
        _refresh_all()
        return
    var who := String(current.get("name", "客人"))
    GameState.record_walkaway()
    EventBus.customer_left.emit(who, "neutral")
    dialogue_text = "%s 空着手走了。\n（声望 -1）" % who
    guest_mood = "happy"
    current = {}
    basket = []
    offered_price = 0
    counter_price = 0
    phase = "idle"
    _refresh_all()


func _on_close_shop() -> void:
    if not current.is_empty():
        _toast("还有客人在柜台前，先接待完。")
        return
    if not (GameState.events.get("pending", []) as Array).is_empty():
        _toast("门外的事还没处理完，先解决再收店。")
        return

    var report := GameState.end_day()
    if _session_active:
        SaveManager.save_slot(SaveManager.AUTO_SLOT, GameState.to_dict())
    _rebuild_goods_order()
    queue = CustomerAI.build_queue(
        GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
        Employees.queue_wait_bonus(GameState) + DecorationSystem.wait_bonus(GameState, Data.decorations), GameState.region,
        Employees.sales_budget_bonus(GameState) + DecorationSystem.budget_bonus(GameState, Data.decorations),
        DecorationSystem.customer_bonus(GameState, Data.decorations),
        GameState.faction_id(),
    )
    GameState.queue = queue
    appraised = {}
    peddler = Peddler.roll(GameState, Data.peddlers, Data.goods.values(), Data.shop_levels)
    GameState.events["pending"] = EventsSystem.roll_daily(
        GameState, Data.events, Data.shop_levels, Data.sects,
    )
    Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
    Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
    dialogue_text = _report_text(report)
    _toast("日结完成，已自动存档。")
    _refresh_all()


func _on_save() -> void:
    save_slot_panel.open("save")


func _on_load() -> void:
    save_slot_panel.open("load")


func _on_resolve_event(event_uid: String, choice: String) -> void:
    var result := EventsSystem.resolve(GameState, event_uid, choice, Data.sects, Data.shop_levels)
    if bool(result.get("ok", false)):
        var event: Dictionary = result.get("event", {})
        dialogue_text = "事件「%s」处理结果：%s。" % [
            String(event.get("title", "")), String(result.get("outcome", "")),
        ]
        _toast("事件已处理。")
    else:
        _toast(String(result.get("reason", "处理失败。")))
    _refresh_all()


func _on_build_crafting(building_id: String) -> void:
    var result := Crafting.build(GameState, building_id, Data.buildings)
    if bool(result.get("ok", false)):
        var level: Dictionary = result.get("level", {})
        _toast("建到 Lv.%d，花了 %d 灵石。" % [
            int(level.get("level", 0)), int(result.get("cost", 0)),
        ])
    else:
        _toast("建造失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_assign_employee(employee_id: String, building_id: String) -> void:
    var result := Crafting.assign_employee(GameState, employee_id, building_id, Data.buildings)
    if bool(result.get("ok", false)):
        _toast("已派驻。")
    else:
        _toast("派驻失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_unassign_employee(building_id: String) -> void:
    Crafting.unassign_employee(GameState, building_id)
    _toast("已撤下。")
    manage_panel.refresh()
    _refresh_all()


func _on_craft_recipe(recipe_id: String) -> void:
    var recipe := Data.get_recipe(recipe_id)
    var result := Crafting.start_recipe(GameState, recipe, Data.goods.values(), Data.buildings)
    if bool(result.get("ok", false)):
        _toast("开工：%s，工钱 %d。" % [
            String(recipe.get("name", recipe_id)), int(result.get("wage", 0)),
        ])
    else:
        _toast("开不了工：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_switch_sect(sect_id: String) -> void:
    var result := Sect.switch_sect(GameState, sect_id, Data.sects)
    if bool(result.get("ok", false)):
        _toast("已改投 %s。" % String((result.get("sect", {}) as Dictionary).get("name", "宗门")))
    else:
        _toast("改投失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_buy_support() -> void:
    var result := Sect.buy_support(GameState, Data.goods.values(), Data.shop_levels, Data.sects)
    if bool(result.get("ok", false)):
        _toast("买了宗门供货，%d 灵石。" % int(result.get("price", 0)))
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_pay_sect_debt() -> void:
    var result := Sect.pay_debt(GameState)
    if bool(result.get("ok", false)):
        _toast("补缴 %d 灵石，还欠 %d。" % [
            int(result.get("paid", 0)), int(result.get("debt", 0)),
        ])
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_breakthrough() -> void:
    var result := GameState.breakthrough()
    if bool(result.get("ok", false)):
        _toast("突破到 %s，花 %d 灵石。" % [
            String((result.get("realm", {}) as Dictionary).get("name", "")),
            int(result.get("cost", 0)),
        ])
    else:
        _toast("突破失败：" + String(result.get("reason", "")))
    _refresh_all()


func _on_auction_bid(index: int) -> void:
    var result := Auction.bid(GameState, index, Data.goods.values(), Data.shop_levels)
    if bool(result.get("ok", false)):
        if bool(result.get("won", false)):
            _toast("拍得！总价 %d 灵石（含佣金）。" % int(result.get("total", 0)))
        else:
            _toast("对手跟价到 %d。" % int(result.get("bid", 0)))
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_accept_commission(uid: String) -> void:
    var result := Auction.accept_commission(GameState, uid)
    if bool(result.get("ok", false)):
        _toast("接下委托：%s。" % String((result.get("commission", {}) as Dictionary).get("title", "")))
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_deliver_commission(uid: String) -> void:
    var result := Auction.deliver_commission(GameState, uid, Data.goods.values(), Data.sects)
    if bool(result.get("ok", false)):
        _toast("交付成功，报酬 %d。" % int((result.get("commission", {}) as Dictionary).get("reward", 0)))
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_list_consignment(goods_id: String, factor: float) -> void:
    var result := Auction.list_consignment(GameState, goods_id, factor, Data.goods.values())
    if bool(result.get("ok", false)):
        _toast("上架寄卖，标价 %d。" % int((result.get("consignment", {}) as Dictionary).get("price", 0)))
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_withdraw_consignment(uid: String) -> void:
    var result := Auction.withdraw_consignment(GameState, uid, Data.goods.values(), Data.shop_levels)
    if bool(result.get("ok", false)):
        _toast("已撤回寄卖。")
    else:
        _toast(String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_travel(region_id: String) -> void:
    if not current.is_empty():
        _toast("先把柜台前的客人送走。")
        return
    var result := Regions.travel(GameState, region_id, Data.regions, Data.shop_levels)
    if bool(result.get("ok", false)):
        peddler = {}
        queue = []
        GameState.queue = []
        current = {}
        basket = []
        phase = "idle"
        var region: Dictionary = result.get("region", {})
        dialogue_text = "搬到 %s，花 %d 灵石。\n今天歇业，结账收店后明日在新区开门。" % [
            String(region.get("name", "")), int(result.get("cost", 0)),
        ]
        _toast("迁店完成，今日歇业。")
    else:
        _toast("迁店失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_manage() -> void:
    manage_panel.open()


func _on_manage_close() -> void:
    manage_panel.close()


func _on_hire_employee(employee_id: String) -> void:
    var template := Data.get_employee(employee_id)
    var result := Employees.hire(GameState, template, Data.shop_levels, Data.employee_traits)
    if bool(result.get("ok", false)):
        _toast("雇了 %s，花了 %d 灵石。" % [
            String((result.get("employee", {}) as Dictionary).get("name", "雇员")),
            int(result.get("cost", 0)),
        ])
    else:
        _toast("招聘失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_train_employee(employee_id: String) -> void:
    var result := Employees.train(GameState, employee_id, Data.employee_levels)
    if bool(result.get("ok", false)):
        var promotions: Array = result.get("promotions", [])
        var promotion_text := ""
        if not promotions.is_empty():
            promotion_text = "，升到 Lv.%d" % int((promotions[promotions.size() - 1] as Dictionary).get("level", 1))
        _toast("培养完成，花费 %d 灵石%s。" % [int(result.get("cost", 0)), promotion_text])
    else:
        _toast("培养失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_decoration_request(request_id: String) -> void:
    var request := String(request_id)
    if request.begins_with("style:"):
        var style_result := DecorationSystem.set_style(GameState, request.substr("style:".length()))
        if bool(style_result.get("ok", false)):
            _toast("店面风格已换成%s。" % String(style_result.get("style", "")))
        else:
            _toast("更换失败：" + String(style_result.get("reason", "")))
        manage_panel.refresh()
        _refresh_all()
        return
    var result := DecorationSystem.buy(GameState, request, Data.decorations)
    if bool(result.get("ok", false)):
        _toast("已购置「%s」，花费 %d 灵石。" % [
            String((result.get("decoration", {}) as Dictionary).get("name", "装修")),
            int(result.get("cost", 0)),
        ])
    else:
        _toast("购置失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_claim_daily(task_id: String) -> void:
    var result := DailySystem.claim(GameState, task_id, Data.daily_tasks)
    if bool(result.get("ok", false)):
        _toast("任务完成：%s，获得 %d 灵石。" % [
            String((result.get("task", {}) as Dictionary).get("name", "任务")), int(result.get("reward", 0)),
        ])
    else:
        _toast("领取失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_fire_employee(employee_id: String) -> void:
    var result := Employees.fire(GameState, employee_id)
    if bool(result.get("ok", false)):
        _toast("解雇了 %s，补偿 %d 灵石。" % [
            String(result.get("name", "雇员")), int(result.get("severance", 0)),
        ])
    else:
        _toast("解雇失败：" + String(result.get("reason", "")))
    manage_panel.refresh()
    _refresh_all()


func _on_rules() -> void:
    _toast("流程：下一位客人 → 选多件货进篮子 → 报整单价 / 接受还价 → 成交；「进货」页可手动补货；行商可买 / 砍价 / 换货，赝品有被识破的风险。")


func _on_story() -> void:
    # 引导：打开主线弹窗由 UI 上报。
    TutorialSystem.note_action(GameState, "open_story")
    StorySystem.sync(GameState, Data.story, Data.endings)
    story_panel.open(StorySystem.status(GameState, Data.story, Data.endings))


func _on_skip_tutorial() -> void:
    TutorialSystem.skip(GameState)
    _toast("已跳过引导，老周不唠叨了。")
    _refresh_all()


func _on_insight() -> void:
    var result := GameState.insight_once(Data.insights)
    if not bool(result.get("ok", false)):
        _toast(String(result.get("reason", "无法参悟")))
        return
    _toast("参悟一次，得悟性 1 点。")
    manage_panel.refresh()
    _refresh_all()


func _on_insight_allocate(insight_id: String) -> void:
    var result := GameState.allocate_insight(Data.insights, insight_id)
    if not bool(result.get("ok", false)):
        _toast(String(result.get("reason", "无法分配")))
        return
    manage_panel.refresh()
    _refresh_all()


func _on_ending() -> void:
    ending_panel.open(EndingsSystem.status(GameState, Data.endings))


func _start_new_game_plus(legacy: Dictionary) -> void:
    GameState.new_game(0, GameState.faction_id(), true, legacy)
    dialogue_text = "二周目。旧的账本已经合上，新的柜台刚刚擦亮。\n你带着上一世的结局记录，重新站在落霞街尾。"
    ending_panel.close()
    _after_state_loaded()
    _refresh_all()


func _on_upgrade_shop() -> void:
    var result := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
    if bool(result.get("ok", false)):
        var level_info: Dictionary = result.get("level", {})
        _rebuild_goods_order()
        dialogue_text = "铺子升到 Lv.%d %s。\n自动补货花了 %d 灵石。" % [
            GameState.shop_level, String(level_info.get("name", "")), int(result.get("spent", 0)),
        ]
        _toast("升级成功：Lv.%d" % GameState.shop_level)
    else:
        _toast("升级失败：" + String(result.get("reason", "")))
    _refresh_all()


func _rebuild_goods_order() -> void:
    goods_order = []
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        if Economy.is_available(GameState, item):
            goods_order.append(key)
    shelf_panel.setup(goods_order)


# ────────────────────────── 篮子辅助 ──────────────────────────

func _basket_limit() -> int:
    if current.is_empty() or phase == "peddler":
        return 1
    return max(1, int(current.get("want_count", 1)))


func _basket_count(goods_id: String) -> int:
    var count := 0
    for item in basket:
        if String(item.get("id", "")) == goods_id:
            count += 1
    return count


func _basket_ids() -> Array:
    var ids: Array = []
    for item in basket:
        ids.append(String(item.get("id", "")))
    return ids


func _basket_name_list() -> String:
    var names: Array = []
    for item in basket:
        var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
        names.append(String(goods.get("name", item.get("id", ""))))
    return "、".join(names)


# ────────────────────────── 刷新 ──────────────────────────

func _refresh_all() -> void:
    var story_result := StorySystem.sync(GameState, Data.story, Data.endings)
    var story_advanced: Array = story_result.get("advanced", [])
    if not story_advanced.is_empty():
        var last: Dictionary = story_advanced[story_advanced.size() - 1]
        hint_text = "主线推进：%s" % String(last.get("title", ""))
    var new_achievements := AchievementsSystem.sync(GameState, Data.achievements)
    if not new_achievements.is_empty():
        var names: Array = []
        for item in new_achievements:
            if item is Dictionary:
                names.append(String((item as Dictionary).get("name", "")))
        hint_text = "成就解锁：%s" % "、".join(names)
    DailySystem.ensure(GameState, Data.daily_tasks)
    top_bar.refresh(_shop_state_text())
    queue_panel.refresh(queue, GameState.events.get("pending", []))
    var stage_cast := ""
    var stage_mood := "happy"
    if phase == "peddler":
        stage_cast = "scattered"
        stage_mood = "thinking"
    elif not current.is_empty():
        stage_cast = String(current.get("identity_key", "scattered"))
        stage_mood = guest_mood
    counter_panel.set_owner_cast(GameState.owner_cast())
    counter_panel.refresh_stage(GameState.shop_level, stage_cast, stage_mood)
    if phase == "peddler":
        counter_panel.show_peddler_guest(peddler)
        counter_panel.refresh_peddler(peddler, appraised)
        counter_panel.refresh_basket([], 1)
    else:
        counter_panel.refresh_customer(current)
        counter_panel.refresh_peddler({}, {})
        counter_panel.refresh_basket(basket, _basket_limit())
    counter_panel.set_dialogue(dialogue_text)
    counter_panel.set_hint(hint_text)
    shelf_panel.refresh(_basket_ids())
    _refresh_buttons()
    if manage_panel.visible:
        manage_panel.refresh()


func _refresh_buttons() -> void:
    var has_customer := not current.is_empty()
    var has_offer := not basket.is_empty()
    var can_next := not queue.is_empty() and GameState.time_left > 0
    var can_close := not has_customer
    bottom_bar.set_state(
        has_customer, has_offer, phase, can_next, can_close,
        SaveManager.has_any_save(), not peddler.is_empty(),
    )
    bottom_bar.set_price(offered_price, has_offer)
    _apply_tutorial_gate()


## 引导门控：只放行当前步 allow 里的动作，其余入口置灰（不送数值、不改流程）。
func _apply_tutorial_gate() -> void:
    var info := TutorialSystem.status(GameState, Data.tutorial)
    if not bool(info.get("active", false)):
        bottom_bar.set_tutorial_hint("")
        return
    bottom_bar.set_tutorial_hint("%s：%s" % [
        String(info.get("npc", "老周")), String(info.get("text", "")),
    ])
    var allow: Array = info.get("allow", [])
    # 高亮目标对应的控件永远可用；其余按 allow 放行，未列出即置灰。
    var gates: Array = [
        [bottom_bar.btn_next, "next_customer", "btn_next"],
        [bottom_bar.btn_peddler, "peddler", ""],
        [bottom_bar.btn_minus, "adjust_price", ""],
        [bottom_bar.btn_plus, "adjust_price", ""],
        [bottom_bar.btn_market, "adjust_price", ""],
        [bottom_bar.btn_quote, "quote", "btn_quote"],
        [bottom_bar.btn_accept, "accept_offer", ""],
        [bottom_bar.btn_leave, "leave_customer", ""],
        [bottom_bar.btn_clear, "clear_basket", ""],
        [bottom_bar.btn_manage, "manage", ""],
        [bottom_bar.btn_close, "close_day", "btn_close"],
    ]
    var highlight := String(info.get("highlight", ""))
    for gate in gates:
        var button_node: Button = gate[0]
        var action := String(gate[1])
        var highlight_key := String(gate[2])
        if not highlight_key.is_empty() and highlight == highlight_key:
            continue
        if allow.has(action):
            continue
        button_node.disabled = true


func _shop_state_text() -> String:
    if phase == "peddler":
        return "接待行商"
    if GameState.time_left <= 0 and not queue.is_empty():
        return "时辰用尽"
    if phase == "counter":
        return "议价中"
    if not current.is_empty():
        return "待客中"
    if queue.is_empty():
        return "今日已毕"
    return "待开场"


func _report_text(report: Dictionary) -> String:
    var text := "【第 %d 天 日结】\n营业额 %d  ·  成本 %d  ·  净利 %d  ·  补货 %d\n成交 %d 单  ·  走掉 %d 人  ·  代接 %d  ·  未接待 %d\n工资 %d  ·  打坐悟道 +%d 修为\n" % [
        int(report.get("day", 0)),
        int(report.get("revenue", 0)),
        int(report.get("cost", 0)),
        int(report.get("profit", 0)),
        int(report.get("restock", 0)),
        int(report.get("deals", 0)),
        int(report.get("walked", 0)),
        int(report.get("autoServed", 0)),
        int(report.get("leftUnserved", 0)),
        int(report.get("wages", 0)),
        int(report.get("meditate", 0)),
    ]
    var quit_names: Array = report.get("quit", [])
    if not quit_names.is_empty():
        text += "欠薪离职：%s\n" % "、".join(quit_names)
    var stolen_penalty := int(report.get("stolenPenalty", 0))
    if stolen_penalty > 0:
        text += "赃物被查，罚 %d 灵石。\n" % stolen_penalty
    return text + "\n天亮了，第 %d 天开门，铺子 Lv.%d。" % [GameState.day, GameState.shop_level]


func _toast(text: String) -> void:
    hint_text = "· " + text
    if counter_panel != null:
        counter_panel.set_hint(hint_text)