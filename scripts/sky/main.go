package main

// 区間を作って選ぶ。使い方: go run . gen <seed> <per> > all.jsonl
import (
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"sort"
	"strconv"
)

type Out struct {
	Rows    []string `json:"rows"`
	Entry   int      `json:"entry"`
	RestTop int      `json:"restTop"`
	RestBot int      `json:"restBot"`
	Pattern int      `json:"pattern"`
	Tier    int      `json:"tier"`
	Limit   int      `json:"limit"`
	Strays  []int    `json:"strays"`
	Sol     [][2]int `json:"sol"`
	Min     int      `json:"min"`
	NoWind  int      `json:"noWind"`
	HawkHit float64  `json:"hawkHit"`
	Seed    int64    `json:"seed"`
	OnPath  int      `json:"onPath"`
}

func key(w map[int]int) string {
	ks := make([]int, 0, len(w))
	for k := range w {
		ks = append(ks, k)
	}
	sort.Ints(ks)
	s := ""
	for _, k := range ks {
		s += strconv.Itoa(k) + ":" + strconv.Itoa(w[k]) + ","
	}
	return s
}

func placeable(s *Section, c int) bool { return s.Rows[c/W][c%W] == '.' }

var budget int
var maxTries = 3000

func solve(s *Section, winds map[int]int, depth int, seen map[string]bool) bool {
	budget--
	if budget < 0 {
		return false
	}
	r := Simulate(s, winds, 12, nil)
	if r.Arrived == 12 {
		return true
	}
	if depth == 0 {
		return false
	}
	cands := make([]int, 0, len(r.Visited))
	for c := range r.Visited {
		if _, ok := winds[c]; !ok && placeable(s, c) {
			cands = append(cands, c)
		}
	}
	sort.Ints(cands)
	for _, c := range cands {
		for k := 1; k <= 3; k++ {
			winds[c] = k
			kk := key(winds)
			if !seen[kk] {
				seen[kk] = true
				if solve(s, winds, depth-1, seen) {
					return true
				}
			}
			delete(winds, c)
		}
	}
	return false
}

func entryRange(p int) (int, int) {
	switch p {
	case 0, 1:
		return 2, 4
	case 2:
		return 1, 4
	default:
		return 1, 5
	}
}

func generate(rng *rand.Rand, pattern, tier int) *Section {
	s := &Section{Pattern: pattern, Tier: tier}
	grid := make([][]byte, H)
	for y := range grid {
		grid[y] = []byte(".........")
	}
	lo, hi := entryRange(pattern)
	s.Entry = lo + rng.Intn(hi-lo+1)
	restN := 2
	if tier < 2 {
		restN = 3
	}
	s.RestTop = rng.Intn(H - restN + 1)
	s.RestBot = s.RestTop + restN - 1
	// 山（下から）
	mounts := 0
	if tier >= 1 {
		mounts = 1 + rng.Intn(1+tier/3)
	}
	for i := 0; i < mounts; i++ {
		x := 2 + rng.Intn(6)
		h := 1 + rng.Intn(3)
		for y := H - 1; y >= H-h; y-- {
			grid[y][x] = 'M'
		}
		if rng.Intn(2) == 0 && x+1 < W-1 {
			for y := H - 1; y >= H-h+1; y-- {
				grid[y][x+1] = 'M'
			}
		}
	}
	free := func(x, y int) bool { return grid[y][x] == '.' }
	clouds := 1 + tier/2
	if tier == 0 {
		clouds = rng.Intn(2)
	}
	for i := 0; i < clouds; i++ {
		x, y := 2+rng.Intn(6), rng.Intn(H)
		if free(x, y) {
			grid[y][x] = 'C'
			if rng.Intn(3) == 0 && x+1 < W && free(x+1, y) {
				grid[y][x+1] = 'C'
			}
		}
	}
	if tier >= 3 {
		for i := 0; i < 1+rng.Intn(2); i++ {
			x, y := 1+rng.Intn(7), 1+rng.Intn(H-1)
			if free(x, y) {
				grid[y][x] = 'U'
			}
		}
	}
	hawks := 0
	if tier >= 2 {
		hawks = 1
	}
	if tier >= 5 && rng.Intn(2) == 0 {
		hawks = 2
	}
	for i := 0; i < hawks; i++ {
		x, y := 3+rng.Intn(5), rng.Intn(H)
		if free(x, y) {
			grid[y][x] = 'H'
		}
	}
	for y := range grid {
		s.Rows[y] = string(grid[y])
	}
	return s
}

func main() {
	if len(os.Args) < 4 {
		fmt.Fprintln(os.Stderr, "go run . gen <seed> <per>")
		os.Exit(2)
	}
	seed, _ := strconv.ParseInt(os.Args[2], 10, 64)
	per, _ := strconv.Atoi(os.Args[3])
	if len(os.Args) > 4 {
		maxTries, _ = strconv.Atoi(os.Args[4])
	}
	enc := json.NewEncoder(os.Stdout)
	for pattern := 0; pattern < 4; pattern++ {
		for tier := 0; tier < 7; tier++ {
			got := 0
			tries := 0
			rej := map[string]int{}
			for got < per && tries < maxTries {
				tries++
				sd := seed*1_000_003 + int64(pattern*100000+tier*10000+tries)
				rng := rand.New(rand.NewSource(sd))
				s := generate(rng, pattern, tier)
				var nw Result
				// 解き方を探す：はぐれた群れの通り道に、向きを直す風を足していく（何度もやり直す）。足りたら要らない風を外す
				var sol map[int]int
				minK := -1
				for t := 0; t < 300; t++ {
					w := steer(s, rng)
					if w != nil && (sol == nil || len(w) < len(sol)) {
						sol = w
					}
				}
				if sol == nil {
					rej["nosol"]++
					continue
				}
				minK = len(sol)
				nw = Simulate(s, map[int]int{}, 12, nil)
				if nw.Arrived*10 > 12*3 {
					rej["nowind"]++
					continue
				}
				// 少ない風で解けないか、深さを限って確かめる
				if minK >= 2 {
					budget = 60000
					if solve(s, map[int]int{}, minK-1, map[string]bool{}) {
						rej["fewer"]++
						continue
					}
				}
				want := 1 + tier/2
				if want > 4 {
					want = 4
				}
				if minK < want {
					rej["easy"]++
					continue
				}
				// 実際に使った風の数
				minK = len(sol)
				s.Limit = minK + 1
				if tier >= 4 {
					s.Limit = minK
				}
				// 怖さ：でたらめに風を置いたとき、鷹が 1 羽以上さらう割合
				hawkHit := -1.0
				if len(s.Hawks()) > 0 {
					hits := 0
					for t := 0; t < 100; t++ {
						w := map[int]int{}
						for k := 0; k < s.Limit; k++ {
							r := Simulate(s, w, 12, nil)
							var c []int
							for v := range r.Visited {
								if _, ok := w[v]; !ok && placeable(s, v) {
									c = append(c, v)
								}
							}
							if len(c) == 0 {
								break
							}
							sort.Ints(c)
							w[c[rng.Intn(len(c))]] = 1 + rng.Intn(3)
						}
						if Simulate(s, w, 12, nil).Hawk > 0 {
							hits++
						}
					}
					hawkHit = float64(hits) / 100
				}
				// 迷い鳥の出る所：2 つ。6 割は解き方の道の上、残りは道の外の空
				solR := Simulate(s, sol, 12, nil)
				var on, off []int
				for c := 0; c < W*H; c++ {
					if !placeable(s, c) || c%W == 0 {
						continue
					}
					if _, ok := sol[c]; ok {
						continue
					}
					if solR.Visited[c] {
						on = append(on, c)
					} else {
						off = append(off, c)
					}
				}
				var strays []int
				onPath := 0
				for i := 0; i < 2; i++ {
					if rng.Float64() < 0.6 && len(on) > 0 {
						j := rng.Intn(len(on))
						strays = append(strays, on[j])
						on = append(on[:j], on[j+1:]...)
						onPath++
					} else if len(off) > 0 {
						j := rng.Intn(len(off))
						strays = append(strays, off[j])
						off = append(off[:j], off[j+1:]...)
					}
				}
				// 迷い鳥がいても解き方で全員着くこと
				st := map[int]int{}
				for _, c := range strays {
					st[c] = 1
				}
				if Simulate(s, sol, 12, st).Arrived < 12 {
					continue
				}
				var solList [][2]int
				for c, k := range sol {
					solList = append(solList, [2]int{c, k})
				}
				sort.Slice(solList, func(a, b int) bool { return solList[a][0] < solList[b][0] })
				enc.Encode(Out{Rows: s.Rows[:], Entry: s.Entry, RestTop: s.RestTop, RestBot: s.RestBot, Pattern: pattern, Tier: tier,
					Limit: s.Limit, Strays: strays, Sol: solList, Min: minK, NoWind: nw.Arrived, HawkHit: hawkHit, Seed: sd, OnPath: onPath})
				got++
			}
			fmt.Fprintf(os.Stderr, "pattern %d tier %d: %d (tries %d) %v\n", pattern, tier, got, tries, rej)
		}
	}
}

// 風 w で飛ばし、はぐれずに全員が restN 段の幅に着くなら、その幅の上の段
func exitWindow(s *Section, w map[int]int, restN int) (int, bool) {
	s.RestTop, s.RestBot = 0, H-1
	r := SimulateRows(s, w)
	if r.lost > 0 || len(r.rows) == 0 {
		return 0, false
	}
	lo, hi := H, -1
	for y := range r.rows {
		if y < lo {
			lo = y
		}
		if y > hi {
			hi = y
		}
	}
	if hi-lo+1 > restN {
		return 0, false
	}
	top := lo
	if top+restN > H {
		top = H - restN
	}
	return top, true
}

// 休み場へ向けて風を足す。全員が着いたら、外しても全員着く風を外して返す
func steer(s *Section, rng *rand.Rand) map[int]int {
	w := map[int]int{}
	mid := (s.RestTop + s.RestBot) / 2
	for step := 0; step < 8; step++ {
		r := Simulate(s, w, 12, nil)
		if r.Arrived == 12 {
			// 要らない風を外す
			ks := make([]int, 0, len(w))
			for k := range w {
				ks = append(ks, k)
			}
			sort.Ints(ks)
			rng.Shuffle(len(ks), func(i, j int) { ks[i], ks[j] = ks[j], ks[i] })
			for _, k := range ks {
				v := w[k]
				delete(w, k)
				if Simulate(s, w, 12, nil).Arrived != 12 {
					w[k] = v
				}
			}
			return w
		}
		var c []int
		for _, v := range r.FailTrail {
			if _, ok := w[v]; !ok && placeable(s, v) {
				c = append(c, v)
			}
		}
		if len(c) == 0 {
			return nil
		}
		cell := c[rng.Intn(len(c))]
		kind := 1 + rng.Intn(3)
		if r.FailKind == 3 && rng.Intn(4) != 0 {
			if r.FailRow < mid {
				kind = WDown
			} else {
				kind = WUp
			}
		}
		w[cell] = kind
	}
	return nil
}
