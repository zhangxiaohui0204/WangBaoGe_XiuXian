class_name CustomerAI
extends RefCounted
## 顾客生成：从身份模板池按日种子抽取，保证同一天客流可复现。


static func build_queue(day: int, seed_value: int) -> Array:
    var queue: Array = []
    var templates: Array = Data.customers
    if templates.is_empty():
        push_error("顾客模板为空，检查 code/data/customers.json")
        return queue

    var rng := RandomNumberGenerator.new()
    rng.seed = hash("queue|%d|%d" % [day, seed_value])

    # 等级未移植，只放一级能出现的顾客
    var pool: Array = []
    for template in templates:
        if template is Dictionary and int(template.get("min_shop_level", 1)) <= 1:
            pool.append(template)
    if pool.is_empty():
        pool = templates

    var count := 3 + rng.randi_range(0, 2)
    for i in count:
        var template = pool[rng.randi_range(0, pool.size() - 1)]
        if not (template is Dictionary):
            continue
        var customer: Dictionary = template.duplicate(true)
        var budget_range = customer.get("budget", [50, 200])
        if budget_range is Array and budget_range.size() >= 2:
            customer["budget"] = rng.randi_range(int(budget_range[0]), int(budget_range[1]))
        customer["patience_left"] = int(customer.get("patience", 3))
        customer["annoyed"] = 0
        customer["uid"] = "%d-%d" % [day, i]
        queue.append(customer)
    return queue