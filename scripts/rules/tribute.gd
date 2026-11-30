class_name Tribute
extends RefCounted
## 상납금 (14차, docs/핀볼_설계.md): 5일 (= 대국 5판) 마다 밤에 기계에게 돈을 냄. 못 내면 게임 끝. 기계를 이기면 엔딩 (그대로).
## 하루 = 도전 한 번 (run.games). 숫자 = data/pinball.cfg [tribute].

static func every() -> int:
	return maxi(1, int(Pinball.num("tribute", "every", 5)))

static func week_of(day: int) -> int:
	return (day - 1) / every() + 1

static func day_in_week(day: int) -> int:
	return (day - 1) % every() + 1

## 오늘 밤이 상납 날인가
static func due(day: int) -> bool:
	return day % every() == 0

## 상납까지 남은 날 (0 = 오늘 밤)
static func days_left(day: int) -> int:
	return every() - day_in_week(day)

static func amount(week: int) -> int:
	if week <= 1:
		return int(Pinball.num("tribute", "first", 40))
	return int(round(Pinball.num("tribute", "base", 90) * pow(Pinball.num("tribute", "grow", 1.4), week - 1)))

## 이번 주 상납금
static func this_week(day: int) -> int:
	return amount(week_of(day))

## 모자람 경고 (상납 warn 일 전부터, 가진 돈이 모자라면 모자란 돈 · 아니면 0)
static func short(day: int, coins: int) -> int:
	if days_left(day) > int(Pinball.num("tribute", "warn", 2)):
		return 0
	return maxi(0, this_week(day) - coins)
