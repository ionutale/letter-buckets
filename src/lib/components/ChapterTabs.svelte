<script lang="ts">
	import { m } from '#lib/paraglide/messages.js';
	import type { PackageId } from '#lib/content/schema.js';
	import ChapterEmblem from './ChapterEmblem.svelte';

	interface Props {
		active: number;
		stamps?: number[];
		packageId?: PackageId;
		onselect: (chapter: number) => void;
	}

	let { active, stamps = [], packageId = 'p1', onselect }: Props = $props();

	interface ChapterTab {
		n: number;
		label: string;
		icon: 'home' | 'farm' | 'town' | 'nature' | 'world';
	}

	const chapters = $derived<ChapterTab[]>(
		packageId === 'p1'
			? [
					{ n: 1, label: m.chapter_home(), icon: 'home' },
					{ n: 2, label: m.chapter_farm(), icon: 'farm' },
					{ n: 3, label: m.chapter_town(), icon: 'town' },
					{ n: 4, label: m.chapter_nature(), icon: 'nature' },
					{ n: 5, label: m.chapter_world(), icon: 'world' }
				]
			: [
					{ n: 1, label: m.chapter_n({ n: 1 }), icon: 'home' },
					{ n: 2, label: m.chapter_n({ n: 2 }), icon: 'farm' },
					{ n: 3, label: m.chapter_n({ n: 3 }), icon: 'town' },
					{ n: 4, label: m.chapter_n({ n: 4 }), icon: 'nature' },
					{ n: 5, label: m.chapter_n({ n: 5 }), icon: 'world' }
				]
	);
</script>

<nav class="tabs" aria-label={m.chapters()}>
	{#each chapters as chapter}
		<button
			type="button"
			class="tab"
			class:active={active === chapter.n}
			aria-pressed={active === chapter.n}
			onclick={() => onselect(chapter.n)}
		>
			<span class="emblem" data-icon={chapter.icon} aria-hidden="true">
				<ChapterEmblem icon={chapter.icon} />
			</span>
			<span class="label">{chapter.label}</span>
			{#if stamps.includes(chapter.n)}
				<span class="stamp" aria-hidden="true">★</span>
			{/if}
		</button>
	{/each}
</nav>

<style>
	.tabs {
		display: flex;
		gap: var(--lb-space-2);
		overflow-x: auto;
		padding-bottom: var(--lb-space-2);
		scrollbar-width: none;
	}
	.tabs::-webkit-scrollbar {
		display: none;
	}
	.tab {
		position: relative;
		display: grid;
		justify-items: center;
		gap: 4px;
		min-width: 96px;
		min-height: 76px;
		padding: var(--lb-space-2);
		border-radius: var(--lb-radius);
		background: var(--lb-paper-2);
		color: var(--lb-ink-soft);
		font-size: var(--lb-text-xs);
		font-weight: 700;
		text-align: center;
	}
	.tab.active {
		background: var(--lb-paper);
		color: var(--lb-ink);
		box-shadow:
			inset 0 0 0 2px var(--lb-ochre),
			var(--lb-shadow-1);
	}
	.emblem {
		font-size: 30px;
		line-height: 0;
	}
	.label {
		max-width: 88px;
		line-height: 1.15;
	}
	.stamp {
		position: absolute;
		top: 4px;
		right: 6px;
		color: var(--lb-gold);
		font-size: 1rem;
	}
</style>
