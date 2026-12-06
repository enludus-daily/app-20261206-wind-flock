package main

// 飛ぶ決まり（App/Sources/Model/Flight.swift と同じ）。
// 盤は横 W × 縦 H のマス。群れ（何羽かのかたまり）は毎刻、右へ 1 マス進む。
// いるマスの風：上 → 右上へ、下 → 右下へ、追い風 → 右へ 2 マス。上昇気流（地形）は上と同じ。
// 山に入ろうとすると、その列で 1 段上がる（上も山ならその場）。
// 雷雲のマスに入ると 1 羽はぐれる。迷い鳥のマスに入ると拾う。右の端を越えたとき、休み場の段なら着く、ちがえばはぐれる。
// 同じマスの群れは 1 つにまとまる。鷹は、まわり 1 マスにいて、まわりに仲間の群れがいない 3 羽以下の群れから 1 羽さらう（1 区間に 1 回）。

const W = 9
const H = 7
const MaxTicks = 40

const (
	WNone = 0
	WUp   = 1
	WDown = 2
	WTail = 3
)

type Group struct {
	X, Y, N int
}

type Section struct {
	Rows    [H]string
	Entry   int
	RestTop int
	RestBot int
	Pattern int
	Tier    int
	Limit   int
	Strays  []int
	Sol     map[int]int
}

func (s *Section) at(x, y int) byte {
	if x < 0 || x >= W || y < 0 || y >= H {
		return '.'
	}
	return s.Rows[y][x]
}

func (s *Section) blocked(x, y int) bool { return s.at(x, y) == 'M' }

func (s *Section) Hawks() []int {
	var hs []int
	for y := 0; y < H; y++ {
		for x := 0; x < W; x++ {
			if s.Rows[y][x] == 'H' {
				hs = append(hs, y*W+x)
			}
		}
	}
	return hs
}

// Formation: 入ってくる群れ（x は盤の左の外）
func Formation(pattern, entry, birds int) []Group {
	var g []Group
	switch pattern {
	case 0: // V（ガン・ハクチョウ）
		g = []Group{{-1, entry, 4}, {-2, entry - 1, 2}, {-2, entry + 1, 2}, {-3, entry - 2, 2}, {-3, entry + 2, 2}}
	case 1: // ばらけた群れ（ツバメ・アジサシ）
		g = []Group{{-1, entry - 2, 2}, {-1, entry, 3}, {-1, entry + 2, 2}, {-2, entry - 1, 2}, {-2, entry + 1, 3}}
	case 2: // ななめの列（ツル）
		g = []Group{{-1, entry - 1, 3}, {-2, entry, 3}, {-3, entry + 1, 3}, {-4, entry + 2, 3}}
	default: // 2 つのかたまり（カモ）
		g = []Group{{-1, entry - 1, 4}, {-2, entry + 1, 4}, {-3, entry - 1, 4}}
	}
	// 羽数が減っていたら、うしろの群れから減らす
	total := 0
	for _, x := range g {
		total += x.N
	}
	for i := len(g) - 1; total > birds && i >= 0; i-- {
		for g[i].N > 0 && total > birds {
			g[i].N--
			total--
		}
	}
	out := g[:0]
	for _, x := range g {
		if x.N > 0 {
			out = append(out, x)
		}
	}
	return out
}

type Result struct {
	Arrived, Cloud, Hawk, Missed, Picked, Bumps int
	Visited                                     map[int]bool
	// 群れごとの通ったマス（解き手の候補）
	Trails [][]int
	// 最初にはぐれた群れ（解き方を探すため）：通ったマス・理由（1 雲 2 鷹 3 段ちがい）・抜けた段
	FailTrail []int
	FailKind  int
	FailRow   int
}

func (r *Result) fail(trail []int, kind, row int) {
	if r.FailKind != 0 {
		return
	}
	r.FailTrail = append([]int(nil), trail...)
	r.FailKind = kind
	r.FailRow = row
}

func Simulate(s *Section, winds map[int]int, birds int, strays map[int]int) Result {
	groups := Formation(s.Pattern, s.Entry, birds)
	trail := make([][]int, len(groups))
	ids := make([]int, len(groups))
	for i := range ids {
		ids[i] = i
	}
	st := map[int]int{}
	for k, v := range strays {
		st[k] = v
	}
	hawks := s.Hawks()
	hawkAlive := make([]bool, len(hawks))
	for i := range hawkAlive {
		hawkAlive[i] = true
	}
	r := Result{Visited: map[int]bool{}}
	for t := 0; t < MaxTicks && len(groups) > 0; t++ {
		type ng struct {
			g  Group
			id int
		}
		var next []ng
		for gi, g := range groups {
			eff := WNone
			if g.X >= 0 && g.X < W {
				c := g.Y*W + g.X
				if w, ok := winds[c]; ok {
					eff = w
				} else if s.at(g.X, g.Y) == 'U' {
					eff = WUp
				}
			}
			tx, ty := g.X+1, g.Y
			switch eff {
			case WUp:
				ty = g.Y - 1
			case WDown:
				ty = g.Y + 1
			case WTail:
				if !s.blocked(g.X+1, g.Y) && !s.blocked(g.X+2, g.Y) {
					tx = g.X + 2
				}
			}
			if ty < 0 {
				ty = 0
			}
			if ty > H-1 {
				ty = H - 1
			}
			if s.blocked(tx, ty) {
				r.Bumps++
				tx = g.X
				if g.Y > 0 && !s.blocked(g.X, g.Y-1) {
					ty = g.Y - 1
				} else {
					ty = g.Y
				}
			}
			n := g.N
			if tx >= 0 && tx < W {
				c := ty*W + tx
				if s.at(tx, ty) == 'C' {
					n--
					r.Cloud++
					r.fail(trail[ids[gi]], 1, ty)
				}
				if v, ok := st[c]; ok && v > 0 {
					n += v
					r.Picked += v
					delete(st, c)
				}
				r.Visited[c] = true
				trail[ids[gi]] = append(trail[ids[gi]], c)
			}
			if n <= 0 {
				continue
			}
			if tx >= W {
				if ty >= s.RestTop && ty <= s.RestBot {
					r.Arrived += n
				} else {
					r.Missed += n
					r.fail(trail[ids[gi]], 3, ty)
				}
				continue
			}
			// まとまる
			merged := false
			for k := range next {
				if next[k].g.X == tx && next[k].g.Y == ty {
					next[k].g.N += n
					merged = true
					break
				}
			}
			if !merged {
				next = append(next, ng{Group{tx, ty, n}, ids[gi]})
			}
		}
		groups = groups[:0]
		ids = ids[:0]
		for _, x := range next {
			groups = append(groups, x.g)
			ids = append(ids, x.id)
		}
		// 鷹
		for hi, h := range hawks {
			if !hawkAlive[hi] {
				continue
			}
			hx, hy := h%W, h/W
			best := -1
			for i, g := range groups {
				if g.X < 0 || abs(g.X-hx) > 1 || abs(g.Y-hy) > 1 || g.N > 3 {
					continue
				}
				alone := true
				for j, o := range groups {
					if j != i && abs(o.X-g.X) <= 1 && abs(o.Y-g.Y) <= 1 {
						alone = false
						break
					}
				}
				if !alone {
					continue
				}
				if best < 0 || g.N < groups[best].N || (g.N == groups[best].N && (g.Y < groups[best].Y || (g.Y == groups[best].Y && g.X < groups[best].X))) {
					best = i
				}
			}
			if best >= 0 {
				groups[best].N--
				r.Hawk++
				r.fail(trail[ids[best]], 2, groups[best].Y)
				hawkAlive[hi] = false
			}
		}
		k := 0
		for i, g := range groups {
			if g.N > 0 {
				groups[k] = g
				ids[k] = ids[i]
				k++
			}
		}
		groups = groups[:k]
		ids = ids[:k]
	}
	for _, g := range groups {
		r.Missed += g.N
	}
	r.Trails = trail
	return r
}

func abs(a int) int {
	if a < 0 {
		return -a
	}
	return a
}

type rowsResult struct {
	rows map[int]bool
	lost int
}

// 休み場をどこにも置かずに飛ばし、右の端を越えた段を集める
func SimulateRows(s *Section, w map[int]int) rowsResult {
	out := rowsResult{rows: map[int]bool{}}
	for y := 0; y < H; y++ {
		s.RestTop, s.RestBot = y, y
		r := Simulate(s, w, 12, nil)
		if y == 0 {
			out.lost = r.Cloud + r.Hawk
		}
		if r.Arrived > 0 {
			out.rows[y] = true
		}
	}
	return out
}
