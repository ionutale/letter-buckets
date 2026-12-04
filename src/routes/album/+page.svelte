<script lang="ts">
	import { onMount } from 'svelte';
	import { goto } from '$app/navigation';
	import { m } from '#lib/paraglide/messages.js';
	import { getLocale, localizeHref } from '#lib/paraglide/runtime.js';
	import type { Locale, PackageId } from '#lib/content/schema.js';
	import { getLevelContent, getStickerArt } from '#lib/content/index.js';
	import {
		BADGE_ORDER,
		chapterBadges,
		chapterForLevel,
		loadSave,
		resolveActivePackage,
		stickerLevels,
		MAX_LEVEL,
		type ChapterBadge,
		type SaveData
	} from '#lib/storage/save.js';
	import ChapterEmblem from '#lib/components/ChapterEmblem.svelte';

	type ChapterIcon = 'home' | 'farm' | 'town' | 'nature' | 'world';

	const ICONS: ChapterIcon[] = ['home', 'farm', 'town', 'nature', 'world'];

	let data = $state<SaveData | null>(null);
	let locale = $state<Locale>('en');
	let packageId = $state<PackageId>('p1');
	let broken = $state<Record<number, boolean>>({});
	let active = $state(1);
	let track = $state<HTMLElement | null>(null);

	onMount(() => {
		locale = getLocale() as Locale;
		packageId = resolveActivePackage(localStorage, locale);
		data = loadSave(localStorage, packageId);
		active = currentChapter(data);
		requestAnimationFrame(() => scrollToChapter(active, false));
	});

	function currentChapter(value: SaveData): number {
		const progress = value.locales[locale];
		return chapterForLevel(Math.min(MAX_LEVEL, progress.clearedThrough + 1));
	}

	function chapterLabel(chapter: number): string {
		if (packageId !== 'p1') return m.chapter_n({ n: chapter });
		const labels = [
			m.chapter_home,
			m.chapter_farm,
			m.chapter_town,
			m.chapter_nature,
			m.chapter_world
		];
		return labels[chapter - 1]();
	}

	function badgeLabel(badge: ChapterBadge): string {
		const labels = {
			star: m.badge_star,
			firsttry: m.badge_firsttry,
			nohints: m.badge_nohints,
			helpfree: m.badge_helpfree
		} as const;
		return labels[badge]();
	}

	function scrollToChapter(chapter: number, smooth = true): void {
		active = chapter;
		const spread = track?.children[chapter - 1] as HTMLElement | undefined;
		if (!spread || !track) return;
		track.scrollTo({
			left: spread.offsetLeft - track.offsetLeft,
			behavior: smooth ? 'smooth' : 'auto'
		});
	}

	const progress = $derived(data?.locales[locale] ?? null);
	const stickers = $derived(progress ? stickerLevels(progress) : []);
	const spreads = $derived(
		[1, 2, 3, 4, 5].map((chapter) => ({
			chapter,
			icon: ICONS[chapter - 1],
			label: chapterLabel(chapter),
			levels: Array.from({ length: 10 }, (_, index) => (chapter - 1) * 10 + index + 1),
			done: Math.max(0, Math.min(10, (progress?.clearedThrough ?? 0) - (chapter - 1) * 10)),
			badges: progress ? chapterBadges(progress, chapter) : []
		}))
	);
	const packageLabel = $derived(
		packageId === 'p3' ? m.package_3() : packageId === 'p2' ? m.package_2() : m.package_1()
	);
</script>

<svelte:head>
	<title>{m.album()} — {m.app_name()}</title>
</svelte:head>

<main class="album lb-safe">
	<header class="top">
		<a class="round" href={localizeHref('/')} aria-label={m.back()}>←</a>
		<h1>{m.album()}</h1>
		<span class="chip">{packageLabel}</span>
	</header>

	<p class="count">{m.album_progress({ done: stickers.length, total: MAX_LEVEL })}</p>

	<!-- A scrollable region must be focusable so it can be scrolled from the keyboard. -->
	<!-- svelte-ignore a11y_no_noninteractive_tabindex -->
	<div class="track" bind:this={track} tabindex="0" role="region" aria-label={m.album()}>
		{#each spreads as spread (spread.chapter)}
			<section
				class="spread"
				data-chapter={spread.chapter}
				aria-labelledby={`chapter-${spread.chapter}`}
			>
				<header class="spread-head">
					<span class="chapter-sticker" class:earned={spread.badges.includes('star')}>
						<ChapterEmblem icon={spread.icon} />
					</span>
					<div>
						<h2 id={`chapter-${spread.chapter}`}>{spread.label}</h2>
						<p>{m.album_progress({ done: spread.done, total: 10 })}</p>
					</div>
				</header>

				<ul class="grid">
					{#each spread.levels as level (level)}
						{@const theme = getLevelContent(locale, level, packageId).theme}
						<li>
							{#if stickers.includes(level)}
								<button
									type="button"
									class="sticker"
									class:broken={broken[level]}
									aria-label={m.sticker_aria({ theme, n: level })}
									onclick={() => void goto(localizeHref(`/levels/${level}`))}
								>
									{#if broken[level]}
										{level}
									{:else}
										<img
											src={getStickerArt(level, packageId)}
											alt=""
											loading="lazy"
											decoding="async"
											onerror={() => (broken[level] = true)}
										/>
									{/if}
								</button>
							{:else}
								<span class="slot empty" aria-label={m.sticker_empty({ n: level })}>{level}</span>
							{/if}
						</li>
					{/each}
				</ul>

				<ul class="badges" aria-label={m.badges_new()}>
					{#each BADGE_ORDER as badge (badge)}
						{@const earned = spread.badges.includes(badge)}
						<li class="badge" class:earned data-badge={badge}>
							<span class="mark" aria-hidden="true">{earned ? '★' : '·'}</span>
							<span>{badgeLabel(badge)}</span>
							{#if !earned}<span class="state">{m.badge_not_yet()}</span>{/if}
						</li>
					{/each}
				</ul>
			</section>
		{/each}
	</div>

	<nav class="dots" aria-label={m.album()}>
		{#each spreads as spread (spread.chapter)}
			<button
				type="button"
				class="dot"
				class:on={active === spread.chapter}
				aria-current={active === spread.chapter ? 'true' : undefined}
				aria-label={spread.label}
				onclick={() => scrollToChapter(spread.chapter)}
			></button>
		{/each}
	</nav>
</main>

<style>
	.album {
		display: grid;
		align-content: start;
		gap: var(--lb-space-3);
		max-width: 720px;
		margin-inline: auto;
	}
	.top {
		display: flex;
		align-items: center;
		gap: var(--lb-space-3);
	}
	h1 {
		flex: 1 1 auto;
		min-width: 0;
		font-size: var(--lb-text-lg);
		overflow: hidden;
		text-overflow: ellipsis;
		white-space: nowrap;
	}
	.round {
		display: grid;
		place-items: center;
		width: 48px;
		height: 48px;
		border-radius: 50%;
		background: var(--lb-paper-2);
		color: var(--lb-ink);
		box-shadow: inset 0 0 0 2px var(--lb-border);
		font-size: 1.2rem;
		text-decoration: none;
	}
	.chip {
		flex: 0 0 auto;
		margin-left: auto;
		white-space: nowrap;
		padding: var(--lb-space-1) var(--lb-space-3);
		border-radius: var(--lb-radius-pill);
		background: var(--lb-paper-2);
		box-shadow: inset 0 0 0 2px var(--lb-border);
		color: var(--lb-ink-soft);
		font-size: var(--lb-text-xs);
		font-weight: 800;
	}
	.count {
		margin: 0;
		color: var(--lb-ink-soft);
		font-size: var(--lb-text-sm);
		font-weight: 800;
	}
	.track {
		display: flex;
		gap: var(--lb-space-3);
		overflow-x: auto;
		padding-bottom: var(--lb-space-2);
		scroll-snap-type: x mandatory;
		scrollbar-width: none;
	}
	.track::-webkit-scrollbar {
		display: none;
	}
	.spread {
		flex: 0 0 100%;
		display: grid;
		gap: var(--lb-space-3);
		padding: var(--lb-space-4);
		border-radius: var(--lb-radius);
		background: var(--lb-paper-2);
		box-shadow:
			inset 0 0 0 2px var(--lb-border),
			var(--lb-shadow-1);
		scroll-snap-align: start;
	}
	.spread-head {
		display: flex;
		align-items: center;
		gap: var(--lb-space-3);
	}
	.spread-head h2 {
		margin: 0;
		font-size: var(--lb-text-md);
	}
	.spread-head p {
		margin: 0;
		color: var(--lb-ink-soft);
		font-size: var(--lb-text-xs);
		font-weight: 800;
	}
	.chapter-sticker {
		display: grid;
		place-items: center;
		width: 48px;
		height: 48px;
		border-radius: 50%;
		background: var(--lb-paper);
		box-shadow:
			inset 0 0 0 2px var(--lb-border),
			var(--lb-shadow-1);
		color: var(--lb-ink-soft);
		font-size: 24px;
	}
	.chapter-sticker.earned {
		background: var(--lb-gold);
		box-shadow:
			inset 0 0 0 2px color-mix(in srgb, var(--lb-gold) 60%, var(--lb-ink)),
			var(--lb-shadow-1);
		color: var(--lb-ink);
	}
	.grid {
		display: grid;
		grid-template-columns: repeat(5, minmax(0, 1fr));
		gap: var(--lb-space-2);
		margin: 0;
		padding: 0;
		list-style: none;
	}
	.grid li {
		display: grid;
	}
	.sticker,
	.slot {
		display: grid;
		place-items: center;
		aspect-ratio: 1;
		width: 100%;
		min-height: 44px;
		padding: 4px;
		border-radius: 12px;
		font-weight: 800;
	}
	.sticker {
		background: var(--lb-paper);
		box-shadow:
			0 0 0 2px var(--lb-paper),
			0 0 0 3px var(--lb-border),
			var(--lb-shadow-1);
		transform: rotate(-1.5deg);
	}
	.grid li:nth-child(2n) .sticker {
		transform: rotate(1.5deg);
	}
	.sticker img {
		width: 100%;
		height: 100%;
		border-radius: 9px;
		object-fit: cover;
	}
	.sticker.broken {
		background: var(--lb-paper-2);
		box-shadow: inset 0 0 0 2px var(--lb-border);
		color: var(--lb-ink-soft);
		transform: none;
	}
	.slot.empty {
		background: transparent;
		box-shadow: inset 0 0 0 2px var(--lb-border);
		color: var(--lb-ink);
		font-size: var(--lb-text-xs);
	}
	.badges {
		display: grid;
		grid-template-columns: repeat(2, minmax(0, 1fr));
		gap: var(--lb-space-2);
		margin: 0;
		padding: 0;
		list-style: none;
	}
	.badge {
		display: grid;
		grid-template-columns: 18px minmax(0, 1fr);
		align-items: center;
		gap: 0 var(--lb-space-2);
		padding: var(--lb-space-1) var(--lb-space-2);
		border-radius: var(--lb-radius-sm);
		color: var(--lb-ink-soft);
		font-size: var(--lb-text-xs);
		font-weight: 800;
		line-height: 1.2;
	}
	.badge .mark {
		grid-row: span 2;
		display: grid;
		place-items: center;
		width: 18px;
		height: 18px;
		border-radius: 50%;
		background: var(--lb-paper);
		box-shadow: inset 0 0 0 2px var(--lb-border);
	}
	.badge.earned {
		color: var(--lb-ink);
	}
	.badge .state {
		color: var(--lb-ink-soft);
		font-size: 10px;
		font-weight: 700;
	}
	.badge.earned .mark {
		background: var(--lb-gold);
		box-shadow: none;
	}
	.badge.earned[data-badge='firsttry'] .mark {
		background: var(--lb-leaf);
		color: var(--lb-paper);
	}
	.badge.earned[data-badge='nohints'] .mark {
		background: var(--lb-berry);
		color: var(--lb-paper);
	}
	.dots {
		display: flex;
		justify-content: center;
		gap: var(--lb-space-1);
	}
	.dot {
		width: 44px;
		height: 44px;
		padding: 0;
		background: none;
		display: grid;
		place-items: center;
	}
	.dot::after {
		content: '';
		width: 8px;
		height: 8px;
		border-radius: 50%;
		background: var(--lb-border);
	}
	.dot.on::after {
		width: 18px;
		border-radius: var(--lb-radius-pill);
		background: var(--lb-ochre);
	}
</style>
